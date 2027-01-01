import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/memory_secure_store.dart';
import '../support/stored_phone.dart';

/// The app and the server of `backend/` together. The server has to run with the
/// test key, see `docs/environments.md`:
///
/// ```bash
/// flutter test --dart-define=RESCUEMESH_TEST_SERVER=http://127.0.0.1:3000 \
///   --dart-define=RESCUEMESH_TEST_INVITATION=XXXX-XXXX-XXXX \
///   test/app/real_server_test.dart
/// ```
///
/// The invitation is for admin@example.org, and works once.
void main() {
  const address = String.fromEnvironment('RESCUEMESH_TEST_SERVER');
  const invitation = String.fromEnvironment('RESCUEMESH_TEST_INVITATION');
  final config = AppEnvironmentConfig(
    environment: AppEnvironment.development,
    apiBaseUri: Uri.tryParse(address),
  );

  // The server may know the keys of an earlier run. Two phones that read the clock
  // one after the other can get the same time, and so the same key.
  var lastPhone = DateTime.now().microsecondsSinceEpoch;
  StoredPhone phone() {
    final phone = StoredPhone(
      ++lastPhone,
      centreKey: config.centreKey,
      clock: DateTime.now,
      provenTrustLevel: (deviceId) async => deviceId == config.centreServerId
          ? SenderTrustLevel.organisation
          : SenderTrustLevel.guest,
    );
    addTearDown(phone.close);
    return phone;
  }

  AccountKeeper accountOn(StoredPhone phone) => AccountKeeper(
    server: HttpAccountServer(ServerConnection(config.apiBaseUri!)),
    store: SecureAccountStore(MemorySecureStore()),
    identities: phone.identities,
    describe: () async => (
      platform: 'android',
      appVersion: '0.1.0',
      capabilities: PhoneCapabilities.ofThisVersion(
        takes: await phone.inbox.takes(),
      ),
    ),
    serverId: config.centreServerId!,
    isExercise: true,
  );

  /// Until there is nothing more to upload.
  Future<void> upload(StoredPhone phone) async {
    final stock = StoredUploadStock(
      phone.database,
      inbox: phone.inbox,
      outgoing: phone.outgoing,
    );
    final uploads = ServerUploads(
      openStock: () async => stock,
      server: HttpCoordinationServer(
        ServerConnection(config.apiBaseUri!),
        signer: phone.signer,
      ),
      readInternet: () async => InternetAccess.working,
      onChange: () {},
    )..turn(isOn: true);
    addTearDown(uploads.dispose);
    final watch = Stopwatch()..start();
    while ((await stock.load()).isNotEmpty) {
      if (watch.elapsed > const Duration(seconds: 20)) {
        fail('The server did not take them: ${uploads.problem?.name}.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    uploads.dispose();
  }

  /// What a member says, and what is new for them, as the app does it.
  ({OrganisationSync sync, StoredSyncStock stock}) syncOn(
    StoredPhone phone,
    AccountKeeper account, {
    bool losesFirstAnswer = false,
  }) {
    final stock = StoredSyncStock(
      phone.store,
      signer: phone.signer,
      isExercise: true,
    );
    final server = HttpSyncServer(
      ServerConnection(config.apiBaseUri!),
      serverId: config.centreServerId!,
    );
    final sync = OrganisationSync(
      openStock: () async => stock,
      server: losesFirstAnswer ? _LostAnswer(server) : server,
      account: account,
      readDevice: () async =>
          const DeviceReading(internet: InternetAccess.working),
      usesLittleData: () => false,
      onChange: () {},
    );
    addTearDown(sync.dispose);
    return (sync: sync, stock: stock);
  }

  /// Somebody says "I can help" on one phone, and the office learns it.
  Future<void> tellsTheOffice({
    required StoredPhone from,
    required AccountKeeper by,
    required StoredPhone at,
    required AccountKeeper to,
  }) async {
    final reader = (await to.load())!;
    final OfflineAuthorisationSnapshot(:accountId, :grants) =
        reader.authorisation.snapshot;
    final organisationId = grants.single.organisationId;
    const regionId = 'region_addis_bole';

    final connection = ServerConnection(config.apiBaseUri!);
    addTearDown(connection.close);
    final limited = await connection.send(
      'PUT',
      [
        ...['api', 'organisations', organisationId],
        ...['members', accountId, 'regions'],
      ],
      body: {
        'regionIds': [regionId],
      },
      session: reader.session,
    );
    expect(limited.status, HttpStatus.noContent, reason: '${limited.json}');
    await by.renew();
    final writer = (await by.load())!.authorisation.snapshot;
    expect(writer.grants.single.regionIds, [regionId]);

    Future<List<String>> news() async => [
      for (final row
          in await at.database
              .customSelect('SELECT message FROM sync_subjects')
              .get())
        row.read('message'),
    ];
    final office = syncOn(at, to);
    await office.sync.workOnce();
    expect(office.sync.problem, isNull);
    expect(await office.stock.bookmark(accountId, organisationId), isNotNull);
    expect(await news(), isEmpty);

    final member = syncOn(from, by, losesFirstAnswer: true);
    await member.stock.write([
      NewCommand.availability(
        accountId: writer.accountId,
        organisationId: organisationId,
        regionId: regionId,
        lasts: const Duration(hours: 8),
      ),
    ]);
    // The server has it, but its answer was lost. So the phone sends it again.
    await member.sync.workOnce();
    expect(member.sync.problem, SyncProblem.noAnswer);
    final open = (await member.stock.told(writer.accountId)).single;
    expect((open.state, open.hasLeft), (CommandState.queued, true));
    await member.sync.updateNow();
    expect(member.sync.problem, isNull);
    final told = (await member.stock.told(writer.accountId)).single;
    expect(told.state, CommandState.received);

    await office.sync.updateNow();
    final (:envelope, :payload) = decodeCompact(
      base64Url.decode(base64Url.normalize((await news()).single)),
    );
    expect(payload, {'accountId': writer.accountId, 'availableMinutes': 480});
    expect(envelope.messageId, told.id);
    final mark = await office.stock.bookmark(accountId, organisationId);
    await office.sync.updateNow();
    expect(await news(), hasLength(1));
    expect(
      (await office.stock.bookmark(accountId, organisationId))!.cursor,
      mark!.cursor,
    );
  }

  test(
    'reports arrive over other phones and directly, and only once',
    () async {
      final (author, first, second) = (phone(), phone(), phone());
      final sos = await author.writeSos();
      final report = await author.writeReport();
      for (final incident in [sos, report]) {
        final message = (await author.give(incident))!;
        await first.inbox.take(message);
        await second.inbox.take(message);
      }

      // Two phones bring the same reports at the same time.
      await Future.wait([upload(first), upload(second)]);
      final answers = [
        for (final item in await first.stock.load())
          if (item.payloadType == PayloadType.messageReceipt &&
              item.onlyFor == null)
            item,
      ];
      expect(answers, hasLength(2));
      expect(await author.stateOf(sos), ReceiptState.queued);
      final back = (await first.stock.give(answers.first))!;
      expect((await author.stock.take(back)).isHere, isTrue);
      // The more important one comes back first.
      expect(await author.stateOf(sos), ReceiptState.received);

      // And its writer has internet too in the end.
      await upload(author);
      expect(await author.stateOf(report), ReceiptState.received);
      final received = {
        for (final receipt in await author.store.incidentReceipts())
          if (receipt.state == ReceiptState.received) receipt.envelopeId,
      };
      expect(received, {
        for (final item in answers)
          (await first.stock.give(item))!.envelope.envelopeId,
      }, reason: 'all phones got the same receipts');
    },
    skip: address.isEmpty ? 'needs a running server' : false,
  );

  test(
    'a phone is registered, blocked from another one, and still has an SOS',
    () async {
      Matcher failsWith(AccountProblem problem) => throwsA(
        isA<AccountException>().having((it) => it.problem, 'problem', problem),
      );
      final (office, lost) = (phone(), phone());
      final (officeAccount, lostAccount) = (accountOn(office), accountOn(lost));
      Future<PhoneAccount> signIn(
        AccountKeeper account,
        String label, {
        String password = 'seven green lanterns',
        String? invitation,
      }) => account.signIn(
        email: 'admin@example.org',
        password: password,
        label: label,
        invitation: invitation,
      );

      final account = await signIn(
        officeAccount,
        'የቢሮ ስልክ',
        invitation: invitation,
      );
      expect(
        account.authorisation.statusAt(DateTime.now()),
        OfflineAuthorisationStatus.active,
      );
      expect(
        account.authorisation.snapshot.grants.single.role,
        OrganisationRole.administrator,
      );
      await expectLater(
        signIn(lostAccount, 'Lost phone', password: 'seven red lanterns'),
        failsWith(AccountProblem.wrongCredentials),
      );
      await signIn(lostAccount, 'Lost phone');
      expect(await lostAccount.renew(), isNotNull);
      await tellsTheOffice(
        from: lost,
        by: lostAccount,
        at: office,
        to: officeAccount,
      );
      final phones = await officeAccount.phones();
      expect(
        {for (final phone in phones) phone.label: phone.isThisPhone},
        {'የቢሮ ስልክ': true, 'Lost phone': false},
      );

      await officeAccount.block(
        phones.firstWhere((phone) => !phone.isThisPhone),
        BlockReason.lost,
      );

      await expectLater(
        lostAccount.renew(),
        failsWith(AccountProblem.deviceRevoked),
      );
      expect(await lostAccount.wasBlocked(), isTrue);
      expect(await lostAccount.load(), isNull);
      // It is the phone of a guest now, and a guest can always send an SOS.
      final sos = await lost.writeSos();
      await upload(lost);
      expect(await lost.stateOf(sos), ReceiptState.received);

      // Somebody who found it, and knows the password, signs in with a new key.
      final before = (await lost.identities.loadOrCreate()).deviceId;
      await signIn(lostAccount, 'Found phone');
      expect((await lost.identities.loadOrCreate()).deviceId, isNot(before));
      expect(await officeAccount.phones(), hasLength(3));

      expect(await officeAccount.signOut(), isTrue);
      expect(await officeAccount.load(), isNull);
    },
    skip: invitation.isEmpty ? 'needs a running server and a code' : false,
  );

  test('the server says no more than it must', () async {
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final request = await client.post(
      '127.0.0.1',
      config.apiBaseUri!.port,
      '/api/mobile/gateway/batch',
    );
    final response = await request.close();
    await response.drain<void>();
    expect(response.statusCode, HttpStatus.badRequest);
    expect(response.headers.value('x-powered-by'), isNull);
  }, skip: address.isEmpty ? 'needs a running server' : false);
}

/// The connection breaks after the server took the first push.
class _LostAnswer implements SyncServer {
  _LostAnswer(this._server);

  final SyncServer _server;
  bool _wasLost = false;

  @override
  Future<List<CommandResult>> push(PhoneAccount account, SyncPush push) async {
    final results = await _server.push(account, push);
    if (_wasLost) return results;
    _wasLost = true;
    throw const AccountException(
      AccountProblem.noAnswer,
      mayHaveHappened: true,
    );
  }

  @override
  Future<SyncPage?> pull(
    PhoneAccount account,
    String organisationId, {
    String? after,
  }) => _server.pull(account, organisationId, after: after);

  @override
  void close() => _server.close();
}

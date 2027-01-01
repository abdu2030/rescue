import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/core/identifiers/opaque_id.dart';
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

  /// Something changes on one phone, and the other one learns it.
  Future<void> tellsTheOffice({
    required StoredPhone from,
    required AccountKeeper by,
    required AccountKeeper to,
  }) async {
    final connection = ServerConnection(config.apiBaseUri!);
    addTearDown(connection.close);
    final serverId = config.centreServerId!;
    final reader = (await to.load())!;
    final OfflineAuthorisationSnapshot(:accountId, :grants) =
        reader.authorisation.snapshot;
    final organisationId = grants.single.organisationId;
    const regionId = 'region_addis_bole';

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
    final writer = (await by.load())!;
    expect(writer.authorisation.snapshot.grants.single.regionIds, [regionId]);

    Future<SyncPage> ask(PhoneAccount account, {String? after}) async {
      final answer = await connection.send(
        'GET',
        SyncPage.path,
        query: SyncPage.question(organisationId, after: after),
        session: account.session,
      );
      expect(answer.status, HttpStatus.ok, reason: '${answer.json}');
      return SyncPage.read(
        answer.json,
        serverId: serverId,
        deviceId: account.authorisation.snapshot.deviceId,
        organisationId: organisationId,
        after: after,
      );
    }

    final before = await ask(reader);
    expect(before.startsAgain, isTrue);
    expect(before.changes, isEmpty);

    final now = DateTime.now();
    final payload = {
      'accountId': writer.authorisation.snapshot.accountId,
      'availableMinutes': 480,
    };
    final command = (
      envelope: await from.signer.sign(
        EnvelopeContent(
          envelopeId: newOpaqueId('env'),
          messageId: newOpaqueId('msg'),
          createdAt: now,
          expiresAt: now.add(const Duration(hours: 72)),
          nodeId: writer.authorisation.snapshot.deviceId,
          logicalCounter: 1,
          priority: MessagePriority.normal,
          trustLevel: SenderTrustLevel.verifiedVolunteer,
          isExercise: true,
          audience: {
            'type': 'organisation',
            'organisationId': organisationId,
            'regionId': regionId,
          },
          hopLimit: 0,
          payloadType: PayloadType.availabilityChanged,
          payloadHash: payloadHashOf(payload),
          encryption: unsealedEncryption,
        ),
      ),
      payload: payload,
    );
    final times = <DateTime>[];
    // The answer was lost, so the phone sends it again.
    for (var i = 0; i < 2; i++) {
      final push = SyncPush(newOpaqueId('push'), [command]);
      final answer = await connection.send(
        'POST',
        SyncPush.path,
        body: push.toJson(DateTime.now()),
        session: writer.session,
      );
      expect(answer.status, HttpStatus.ok, reason: '${answer.json}');
      final results = await push.readAnswer(
        answer.json,
        serverId: serverId,
        deviceId: writer.authorisation.snapshot.deviceId,
      );
      times.add((results.single as CommandAccepted).at);
    }
    expect(times.last, times.first);

    final after = await ask(reader, after: before.cursor);
    expect(after.startsAgain, isFalse);
    final change = after.changes.single as SubjectChanged;
    expect(change.accountId, writer.authorisation.snapshot.accountId);
    final (:envelope, payload: content) = decodeCompact(
      base64Url.decode(base64Url.normalize(change.message)),
    );
    expect(content, payload);
    expect(envelope.messageId, command.envelope.messageId);
    expect((await ask(reader, after: after.cursor)).changes, isEmpty);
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
      await tellsTheOffice(from: lost, by: lostAccount, to: officeAccount);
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

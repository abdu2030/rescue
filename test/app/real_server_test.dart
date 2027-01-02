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
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue_device/device_reading.dart';

import '../support/fake_sync.dart';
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
/// The invitation is for admin@example.org, and works once. With
/// `RESCUEMESH_TEST_ALERT=…`, it also looks for an alert with this headline, which
/// was published before.
void main() {
  const address = String.fromEnvironment('RESCUEMESH_TEST_SERVER');
  const invitation = String.fromEnvironment('RESCUEMESH_TEST_INVITATION');
  const alert = String.fromEnvironment('RESCUEMESH_TEST_ALERT');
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
    keys: ServerKeys(config.centreServerId!),
    isExercise: true,
  );

  /// Everything that the server tells everybody, as the app fetches it. [later] is
  /// how much time passed, because a phone does not ask all the time.
  Future<PublicRecords> askForRecords(
    StoredPhone phone, {
    Duration later = Duration.zero,
  }) async {
    final keys = ServerKeys(config.centreServerId!);
    final stock = StoredRecords(phone.store, keys: keys);
    final fetch = PublicRecordFetch(
      openStock: () async => stock,
      server: HttpRecordServer(
        ServerConnection(config.apiBaseUri!),
        keys: keys,
        isExercise: true,
      ),
      readDevice: () async =>
          const DeviceReading(internet: InternetAccess.working),
      usesLittleData: () => false,
      onChange: () {},
      clock: () => DateTime.now().add(later),
    );
    addTearDown(fetch.dispose);
    final watch = Stopwatch()..start();
    await fetch.workOnce();
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    expect((await stock.bookmark())?.isComplete, isTrue);
    return stock.load();
  }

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
      keys: ServerKeys(config.centreServerId!),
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

  /// The office asks somebody to do something, and takes it back. The app cannot
  /// write that yet, so the test does.
  Future<void> asksForHelp({
    required StoredPhone from,
    required AccountKeeper by,
    required StoredPhone at,
    required AccountKeeper to,
  }) async {
    await by.renew();
    final writer = (await by.load())!;
    final reader = (await to.load())!.authorisation.snapshot;
    final grant = writer.authorisation.snapshot.grants.single;
    final server = HttpSyncServer(
      ServerConnection(config.apiBaseUri!),
      keys: ServerKeys(config.centreServerId!),
    );
    addTearDown(server.close);
    final task = (++lastPhone).toRadixString(16).padLeft(32, '0');
    var counter = 0;
    Future<void> say({required bool isOpen}) async {
      final results = await server.push(
        writer,
        SyncPush('push_${(++lastPhone).toRadixString(16).padLeft(32, '0')}', [
          await signedAssignment(
            from.signer,
            id: (++lastPhone).toRadixString(16).padLeft(32, '0'),
            accountId: writer.authorisation.snapshot.accountId,
            assigneeId: reader.accountId,
            organisationId: grant.organisationId,
            regionId: grant.regionIds.single,
            at: DateTime.now().toUtc(),
            counter: ++counter,
            content: {'assignmentId': 'task_$task', 'isOpen': isOpen},
          ),
        ]),
      );
      expect(results.single, isA<CommandAccepted>());
    }

    final member = syncOn(at, to);
    await say(isOpen: true);
    await member.sync.updateNow();
    expect(member.sync.problem, isNull);
    final asked = (await member.stock.assignments(reader.accountId)).single;
    expect((asked.id, asked.title), ('task_$task', 'Check the bridge'));
    expect(asked.regionId, grant.regionIds.single);

    await say(isOpen: false);
    await member.sync.updateNow();
    expect(await member.stock.assignments(reader.accountId), isEmpty);
  }

  /// Two members say different things about the same emergency without internet.
  /// Nothing gets lost, the office decides, and every phone shows the same.
  Future<void> workTogether({
    required StoredPhone office,
    required AccountKeeper leader,
  }) async {
    final admin = (await leader.load())!;
    final grant = admin.authorisation.snapshot.grants.single;
    final organisationId = grant.organisationId;
    final connection = ServerConnection(config.apiBaseUri!);
    addTearDown(connection.close);

    Future<({AccountKeeper keeper, String id, StoredPhone phone})> member(
      String name,
    ) async {
      final email = '$name@example.org';
      final invited = await connection.send(
        'POST',
        ['api', 'organisations', organisationId, 'invitations'],
        body: {'email': email, 'role': 'responder'},
        session: admin.session,
      );
      expect(invited.status, HttpStatus.created, reason: '${invited.json}');
      final it = phone();
      final keeper = accountOn(it);
      final account = await keeper.signIn(
        email: email,
        password: 'seven blue lanterns',
        label: name,
        invitation: (invited.json! as Map)['code'] as String,
      );
      return (
        keeper: keeper,
        id: account.authorisation.snapshot.accountId,
        phone: it,
      );
    }

    ({IncidentsController incidents, OrganisationSync sync}) pagesOn(
      StoredPhone phone,
      AccountKeeper keeper,
    ) {
      final (:sync, :stock) = syncOn(phone, keeper);
      final incidents = IncidentsController(
        account: keeper,
        openStock: () async => stock,
      );
      addTearDown(incidents.dispose);
      return (incidents: incidents, sync: sync);
    }

    final incidentId =
        'inc_${(++lastPhone).toRadixString(16).padLeft(32, '0')}';
    final server = HttpSyncServer(
      ServerConnection(config.apiBaseUri!),
      keys: ServerKeys(config.centreServerId!),
    );
    addTearDown(server.close);
    var counter = 1000;
    Future<void> give(String assigneeId, {bool isOpen = true}) async {
      final results = await server.push(
        admin,
        SyncPush('push_${(++lastPhone).toRadixString(16).padLeft(32, '0')}', [
          await signedAssignment(
            office.signer,
            id: (++lastPhone).toRadixString(16).padLeft(32, '0'),
            accountId: admin.authorisation.snapshot.accountId,
            assigneeId: assigneeId,
            organisationId: organisationId,
            regionId: grant.regionIds.single,
            at: DateTime.now().toUtc(),
            counter: ++counter,
            content: {
              'assignmentId':
                  'task_${assigneeId.substring(4).padLeft(32, '0')}',
              'incidentId': incidentId,
              'isOpen': isOpen,
            },
          ),
        ]),
      );
      expect(results.single, isA<CommandAccepted>());
    }

    final (dawit, sara) = (await member('dawit'), await member('sara'));
    await give(dawit.id);
    await give(sara.id);
    final ofOffice = pagesOn(office, leader);
    final ofDawit = pagesOn(dawit.phone, dawit.keeper);
    final ofSara = pagesOn(sara.phone, sara.keeper);
    final all = [ofOffice, ofDawit, ofSara];
    Future<void> updateAll() async {
      for (final it in all) {
        await it.sync.updateNow();
        expect(it.sync.problem, isNull);
        await it.incidents.refresh();
      }
    }

    SharedIncident seenBy(IncidentsController incidents) =>
        incidents.incident(organisationId, incidentId)!;

    /// What counts, with the numbers of the messages behind it.
    Map<String, Map<Object, Set<String>>> picture(
      IncidentsController incidents,
    ) => {
      for (final question in IncidentQuestion.values)
        question.name: {
          for (final answer in seenBy(incidents).picture.answersTo(question))
            answer.value: {for (final said in answer.by) said.id},
        },
    };

    await updateAll();
    const people = IncidentQuestion.peopleAffected;
    // Now both are without internet.
    await ofDawit.incidents.say(
      seenBy(ofDawit.incidents),
      answers: {people: 3, IncidentQuestion.incidentType: 'flood'},
      note: 'The road is under water.',
    );
    await ofSara.incidents.say(
      seenBy(ofSara.incidents),
      answers: {people: 5, IncidentQuestion.urgency: 'high'},
      note: 'Two children are on the roof.',
    );
    await updateAll();
    await updateAll();

    for (final it in all) {
      final incident = seenBy(it.incidents);
      expect(picture(it.incidents), picture(ofOffice.incidents));
      expect(incident.picture.openQuestions, [people]);
      expect([
        for (final answer in incident.picture.answersTo(people)) answer.value,
      ], unorderedEquals([3, 5]));
      expect(incident.picture.known(IncidentQuestion.incidentType), 'flood');
      expect(incident.picture.known(IncidentQuestion.urgency), 'high');
      expect(
        [for (final said in incident.picture.changes) said.content.note],
        unorderedEquals([
          'The road is under water.',
          'Two children are on the roof.',
        ]),
      );
    }

    await ofOffice.incidents.say(
      seenBy(ofOffice.incidents),
      answers: {people: 5},
    );
    // Nobody waits for a decision. Sara writes before her phone knows it.
    await ofSara.incidents.say(
      seenBy(ofSara.incidents),
      note: 'The water is rising.',
    );
    await ofOffice.sync.updateNow();
    await give(sara.id, isOpen: false);
    await updateAll();
    await updateAll();

    for (final it in [ofOffice, ofDawit]) {
      final incident = seenBy(it.incidents);
      expect(picture(it.incidents), picture(ofOffice.incidents));
      expect(incident.picture.known(people), 5);
      expect(incident.picture.openQuestions, isEmpty);
      expect(incident.picture.changes, hasLength(4));
      expect(
        incident.picture.changes.where((said) => said.content.isDecision),
        hasLength(1),
      );
    }
    // Her work on it is over. What she wrote before that still counts.
    expect(ofSara.incidents.incident(organisationId, incidentId), isNull);
    final left = await syncOn(
      sara.phone,
      sara.keeper,
    ).stock.incidentChanges(sara.id);
    expect(left.map((said) => said.content.accountId).toSet(), {sara.id});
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

      await asksForHelp(
        from: office,
        by: officeAccount,
        at: lost,
        to: lostAccount,
      );

      await workTogether(office: office, leader: officeAccount);

      // Somebody else meets the phone without internet later.
      final stranger = phone();
      final lostId = (await lost.identities.loadOrCreate()).deviceId;
      final known = StoredKnownPhones(stranger.database);
      await askForRecords(stranger);
      expect(await known.loadWithdrawn(), isNot(contains(lostId)));

      await officeAccount.block(
        phones.firstWhere((phone) => !phone.isThisPhone),
        BlockReason.lost,
      );
      await askForRecords(stranger, later: const Duration(minutes: 16));
      expect(await known.loadWithdrawn(), contains(lostId));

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

  test('a guest gets the alert that was published', () async {
    final guest = phone();
    final records = await askForRecords(guest);
    final found = records.alerts.where((it) => it.title == alert);
    expect(found.single.isActiveAt(DateTime.now()), isTrue);
    expect(found.single.isPractice, isTrue);
    expect(records.fetchedAt, isNotNull);
  }, skip: alert.isEmpty ? 'needs a running server and an alert' : false);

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

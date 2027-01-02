import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../../support/damaged_database.dart';
import '../../support/fake_sync.dart';
import '../../support/in_groups.dart';
import '../../support/maps_on_phone.dart';
import '../../support/memory_device_identities.dart';
import '../../support/memory_secure_store.dart';
import '../../support/signed_receipts.dart';

/// What is left when the storage of this phone is damaged.
void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  late DateTime now;
  final opened = <DeviceStorage>[];

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    directory = Directory.systemTemp.createTempSync('recovery-test');
    secureStore = MemorySecureStore();
    now = DateTime.utc(2026, 8, 7, 12);
  });
  tearDown(() async {
    for (final storage in opened) {
      await storage.close();
    }
    opened.clear();
    directory.deleteSync(recursive: true);
  });

  Directory support(String name) => Directory(p.join(directory.path, name));
  File databaseFile([String name = 'app']) =>
      File(p.join(support(name).path, 'rescuemesh', 'rescuemesh.sqlite'));

  Future<DeviceStorage> open([
    String name = 'app',
    bool isBrief = false,
  ]) async {
    final storage = await openDeviceStorage(
      isBrief: isBrief,
      supportDirectory: support(name),
      secureStore: secureStore,
      isExercise: true,
      clock: () => now,
    );
    opened.add(storage);
    return storage;
  }

  Future<void> close(DeviceStorage storage) async {
    opened.remove(storage);
    await storage.close();
  }

  Future<String> saveSos(DeviceStorage storage) async =>
      (await storage.outbox.queue(
        payloadType: PayloadType.sosCreated,
        priority: MessagePriority.critical,
        details: const {'language': 'am'},
      )).incidentId;

  Future<Set<String?>> incidents(DeviceStorage storage) async => {
    for (final message in await storage.messages.incidentMessages())
      message.incidentId,
  };

  Future<int> number(DeviceStorage storage, String query) async {
    final row = await storage.database.customSelect(query).getSingle();
    return row.data.values.single as int;
  }

  Future<int> highestNumber(DeviceStorage storage) =>
      number(storage, 'SELECT max(logical_counter) FROM outbound_messages');

  Future<int> pageOf(DeviceStorage storage, String table) => number(
    storage,
    "SELECT rootpage FROM sqlite_master WHERE name = '$table'",
  );

  test('one damaged page loses no report, wherever it is', () async {
    final storage = await open();
    final saved = {for (var i = 0; i < 6; i++) await saveSos(storage)};
    final highest = await highestNumber(storage);
    final contents = await number(
      storage,
      "SELECT count(*) FROM dbstat WHERE name = 'sqlite_schema'",
    );
    await close(storage);

    final pages = databaseFile().lengthSync() ~/ databasePageSize;
    final unreadable = <int>[];
    Future<void> damageAndOpen(int page) async {
      final copy = 'copy$page';
      databaseFile(copy).parent.createSync(recursive: true);
      databaseFile().copySync(databaseFile(copy).path);
      damagePage(databaseFile(copy), page);

      final reopened = await open(copy);
      final found = await incidents(reopened);
      expect(found, anyOf(isEmpty, saved), reason: 'page $page');
      if (found.isEmpty) unreadable.add(page);
      expect(
        reopened.putAsideAt,
        found.isEmpty ? now : anyOf(isNull, now),
        reason: 'page $page',
      );
      for (final incidentId in found) {
        // A report without its first revision could not be corrected.
        expect(
          await reopened.messages.revisionsForIncident(incidentId!),
          hasLength(1),
          reason: 'page $page',
        );
      }

      final next = await saveSos(reopened);
      expect(await incidents(reopened), {...found, next});
      expect(await highestNumber(reopened), greaterThan(highest));
      await close(reopened);
    }

    await inGroups([for (var i = 1; i <= pages; i++) i], damageAndOpen);
    // Without the start of the file and its table of contents nothing in it can
    // be found. An SOS can still be saved then.
    expect(unreadable, contains(1));
    expect(unreadable.length, lessThanOrEqualTo(contents));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('an SOS from a clock that was wrong by years is kept too', () async {
    final right = now;
    now = DateTime.utc(1970);
    final storage = await open();
    final sos = await saveSos(storage);
    final page = await pageOf(storage, 'outbound_messages');
    now = right;
    await close(storage);
    // Its message is made from its history then.
    damagePage(databaseFile(), page);

    final recovered = await open();
    expect(await incidents(recovered), {sos});
    expect(await recovered.messages.dueOutbound(now), hasLength(1));
  });

  test('storage that is cut short does not stop an SOS', () async {
    final storage = await open();
    final saved = await saveSos(storage);
    await close(storage);

    final bytes = databaseFile().readAsBytesSync();
    for (final (index, length) in [
      0,
      10,
      databasePageSize,
      bytes.length ~/ 2,
      bytes.length - databasePageSize,
    ].indexed) {
      databaseFile('$index').parent.createSync(recursive: true);
      databaseFile('$index').writeAsBytesSync(bytes.sublist(0, length));
      final reopened = await open('$index');
      final next = await saveSos(reopened);
      expect(
        await incidents(reopened),
        anyOf(equals({next}), equals({saved, next})),
      );
      await close(reopened);
    }
  });

  test('a state that somebody signed for needs its receipt', () async {
    final storage = await open();
    final relayed = await saveSos(storage);
    final message = (await storage.messages.messagesForIncident(
      relayed,
    )).single;
    await storage.messages.recordAttempt(message.envelopeId);
    final receipt = await OtherDevice().receipt(
      ReceiptState.relayed,
      about: MessageEnvelope.fromJson(
        jsonDecode(message.envelopeJson) as Map<String, Object?>,
      ),
      at: now,
    );
    await storage.receipts.accept(receipt.envelope, receipt.payload);
    await storage.database.customStatement(
      'INSERT INTO trusted_devices VALUES (?, ?, ?, ?, ?)',
      ['dev_away', 'key', 'blocked', '$now', '$now'],
    );
    await storage.database.customStatement(
      '''
        INSERT INTO inbound_messages VALUES ('env', 'msg', '', '', 'critical',
          '', NULL, 7, '', 'key', '', 'relayed', ?1, ?2, NULL, '{}', '{}', 4, 0)
      ''',
      [
        now.toIso8601String(),
        now.add(const Duration(hours: 72)).toIso8601String(),
      ],
    );
    for (var way = 1; way <= 2; way++) {
      await storage.database.customStatement(
        "INSERT INTO inbound_ways VALUES ('key', 'msg', ?, ?, 0)",
        [way, now.toIso8601String()],
      );
    }
    final auditPage = await pageOf(storage, 'audit_events');
    final receiptPage = await pageOf(storage, 'message_receipts');
    await close(storage);
    databaseFile('other').parent.createSync(recursive: true);
    databaseFile().copySync(databaseFile('other').path);

    Future<String> stateAfterDamage(String name, int page) async {
      damagePage(databaseFile(name), page);
      final reopened = await open(name);
      expect(reopened.putAsideAt, now);
      // Another phone may have it, so it cannot disappear without a trace.
      expect(await reopened.outbox.withdraw(relayed), isFalse);
      final [known] = await StoredKnownPhones(reopened.database).load();
      expect(known.deviceId, 'dev_away');
      expect(
        await reopened.messages.waysOf(keyId: 'key', messageId: 'msg'),
        hasLength(2),
      );
      return (await reopened.messages.incidentMessages()).single.receiptState;
    }

    expect(await stateAfterDamage('app', auditPage), 'relayed');
    expect(await stateAfterDamage('other', receiptPage), 'queued');
  });

  test('what a member said is kept, and the rest is fetched again', () async {
    final storage = await open();
    await saveSos(storage);
    StoredSyncStock stockOf(DeviceStorage storage) => StoredSyncStock(
      storage.messages,
      signer: DeviceEnvelopeSigner(MemoryDeviceIdentities()),
      isExercise: true,
      clock: () => now,
    );
    await stockOf(storage).write([
      NewCommand.availability(
        accountId: 'acc_1',
        organisationId: 'org_1',
        lasts: const Duration(hours: 4),
      ),
    ]);
    await stockOf(storage).keepPage(
      syncPage('one', changes: [subject('a')]),
      accountId: 'acc_1',
      organisationId: 'org_1',
      after: null,
    );
    final page = await pageOf(storage, 'audit_events');
    await close(storage);
    damagePage(databaseFile(), page);

    final reopened = await open();
    expect(reopened.putAsideAt, now);
    final stock = stockOf(reopened);
    expect(await stock.waiting('acc_1'), hasLength(1));
    // A bookmark without what came before it would hide that for ever.
    expect(await stock.bookmark('acc_1', 'org_1'), isNull);
    expect(await number(reopened, 'SELECT count(*) FROM sync_subjects'), 0);
  });

  test(
    'saved maps are there again, because nobody may have internet',
    () async {
      final storage = await open();
      StoredMaps mapsOf(DeviceStorage storage) => StoredMaps(
        storage.database,
        directory: storage.mapsDirectory,
        clock: () => now,
      );
      final file = mapWith(5000);
      final maps = mapsOf(storage);
      await maps.begin(editionOf(file), wish: MapWish.wanted);
      await maps.append(
        editionOf(file).areaId,
        Stream.value(file),
        onLoaded: (_) {},
      );
      expect(await maps.activate(editionOf(file).areaId), isTrue);
      final page = await pageOf(storage, 'incident_drafts');
      await close(storage);
      damagePage(databaseFile(), page);

      final reopened = await open();

      expect(reopened.putAsideAt, isNotNull);
      final found = (await mapsOf(reopened).load()).single;
      expect(found.state, MapState.active);
      final files = reopened.mapsDirectory.listSync().whereType<File>();
      expect(files.single.readAsBytesSync(), file);
    },
  );

  test('the work without a screen leaves a repair to the app', () async {
    final storage = await open();
    final saved = await saveSos(storage);
    await close(storage);
    final brief = await open('app', true);
    expect(await incidents(brief), {saved});
    await close(brief);

    // The start of the file is damaged, and later its key is gone.
    final before = databaseFile().readAsBytesSync();
    damagePage(databaseFile(), 1);
    await expectLater(open('app', true), throwsA(anything));
    databaseFile().writeAsBytesSync(before);
    final key = secureStore.values.remove('rescuemesh.database.key.v1')!;
    await expectLater(open('app', true), throwsA(anything));
    expect(support('app').listSync(), hasLength(1));

    secureStore.values['rescuemesh.database.key.v1'] = key;
    expect(await incidents(await open()), {saved});
  });

  test('recovery continues after the app was closed in between', () async {
    final storage = await open();
    final saved = await saveSos(storage);
    final page = await pageOf(storage, 'audit_events');
    await close(storage);
    damagePage(databaseFile(), page);
    // The moment after the old storage was put aside.
    databaseFile().parent.renameSync(
      p.join(
        support('app').path,
        'rescuemesh-unreadable-${now.millisecondsSinceEpoch}',
      ),
    );

    final recovered = await open();
    expect(await incidents(recovered), {saved});
    expect(await recovered.outbox.withdraw(saved), isTrue);
    await close(recovered);

    // What was removed since then does not come back.
    final later = await open();
    expect(await incidents(later), isEmpty);
    await close(later);
  });

  test('unreadable storage is deleted after 30 days', () async {
    await close(await open());
    damagePage(databaseFile(), 1);
    await close(await open());
    expect(support('app').listSync(), hasLength(2));

    now = now.add(const Duration(days: 29));
    final storage = await open();
    expect(storage.putAsideAt, DateTime.utc(2026, 8, 7, 12));
    await close(storage);

    now = now.add(const Duration(days: 1));
    expect((await open()).putAsideAt, isNull);
    expect(support('app').listSync(), hasLength(1));
  });

  for (final name in [
    'rescuemesh.database.key.v1',
    'rescuemesh.device.signing_seed',
    'rescuemesh.device.public_key',
    'rescuemesh.device.created_at',
  ]) {
    for (final (what, value) in [('lost', null), ('damaged', '#?')]) {
      test('an SOS can be saved after $name was $what', () async {
        final storage = await open();
        await saveSos(storage);
        final highest = await highestNumber(storage);
        await close(storage);
        expect(secureStore.values.keys, contains(name));
        if (value == null) {
          secureStore.values.remove(name);
        } else {
          secureStore.values[name] = value;
        }

        final reopened = await open();
        final incidentId = await saveSos(reopened);
        final message = (await reopened.messages.messagesForIncident(
          incidentId,
        )).single;
        final envelope = MessageEnvelope.fromJson(
          jsonDecode(message.envelopeJson) as Map<String, Object?>,
        );
        expect(await hasValidSignature(envelope), isTrue);
        if (name.contains('database')) {
          // It is still the same device, so no number may be used again.
          expect(await highestNumber(reopened), greaterThan(highest));
        }
      });
    }
  }
}

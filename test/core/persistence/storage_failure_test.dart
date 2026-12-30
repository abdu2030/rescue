import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/protocol/message_envelope.dart';

import '../../support/in_groups.dart';
import '../../support/memory_secure_store.dart';

/// What a closed app or a power cut may do to saved reports.
void main() {
  late Directory directory;
  late MemorySecureStore secureStore;
  final opened = <DeviceStorage>[];
  var copies = 0;

  // The tests open copies of one database, each once.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    directory = Directory.systemTemp.createTempSync('failure-test');
    secureStore = MemorySecureStore();
  });
  tearDown(() async {
    for (final storage in opened) {
      await storage.close();
    }
    opened.clear();
    directory.deleteSync(recursive: true);
  });

  File file(String support, String name) =>
      File(p.join(directory.path, support, 'rescuemesh', name));

  Future<DeviceStorage> open(String support) async {
    final storage = await openDeviceStorage(
      supportDirectory: Directory(p.join(directory.path, support)),
      secureStore: secureStore,
      isExercise: true,
    );
    opened.add(storage);
    return storage;
  }

  Future<void> close(DeviceStorage storage) async {
    opened.remove(storage);
    await storage.close();
  }

  Future<String> saveSos(DeviceStorage storage) async {
    final QueuedIncident queued = await storage.outbox.queue(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: const {'language': 'am'},
    );
    return queued.incidentId;
  }

  /// The saved incidents. Fails when one of them is only partly there.
  Future<Set<String>> readComplete(DeviceStorage storage) async {
    final messages = await storage.messages.incidentMessages();
    final saved = <String>{};
    for (final message in messages) {
      final incidentId = message.incidentId!;
      expect(
        await storage.messages.revisionsForIncident(incidentId),
        hasLength(1),
      );
      saved.add(incidentId);
    }
    for (final table in ['incident_revisions', 'audit_events']) {
      final rows = await storage.database
          .customSelect('SELECT count(*) AS n FROM $table')
          .getSingle();
      expect(rows.read<int>('n'), saved.length, reason: table);
    }
    return saved;
  }

  /// The files as they are on disk at this moment, which is all that is left
  /// after the system ends the app.
  String copyFiles(String from) {
    final name = 'copy${copies++}';
    Directory(
      p.join(directory.path, name, 'rescuemesh'),
    ).createSync(recursive: true);
    final database = file(from, 'rescuemesh.sqlite');
    final log = file(from, 'rescuemesh.sqlite-wal');
    // Both from the same moment. The app goes on writing in the background, but
    // an app that was ended does not.
    List<int> databaseBytes;
    List<int> logBytes;
    do {
      logBytes = log.readAsBytesSync();
      databaseBytes = database.readAsBytesSync();
    } while (!listEquals(logBytes, log.readAsBytesSync()));
    file(name, 'rescuemesh.sqlite').writeAsBytesSync(databaseBytes);
    file(name, 'rescuemesh.sqlite-wal').writeAsBytesSync(logBytes);
    return name;
  }

  test('every saved SOS reaches the disk before it is called saved', () async {
    final storage = await open('app');
    final setting = await storage.database
        .customSelect('PRAGMA synchronous')
        .getSingle();
    // 2 is FULL. With less, a power cut can lose the last reports.
    expect(setting.data.values.single, 2);
  });

  test('no SOS is lost when the app is killed at once, in 50 tries', () async {
    final storage = await open('app');
    final random = Random(7);
    final stored = <String>{};
    final snapshots = <String, Set<String>>{};
    for (var i = 0; i < 50; i++) {
      final sos = await storage.outbox.storeUnsigned(
        payloadType: PayloadType.sosCreated,
        priority: MessagePriority.critical,
        details: const {'language': 'am'},
      );
      stored.add(sos.incidentId);
      final queuing = storage.outbox.queueStored(sos);
      // Before, while, and after it is signed and queued.
      await Future<void>.delayed(Duration(microseconds: random.nextInt(9000)));
      snapshots[copyFiles('app')] = {...stored};
      await queuing;
    }

    await inGroups([...snapshots.entries], (snapshot) async {
      final MapEntry(key: copy, value: expected) = snapshot;
      final reopened = await open(copy);
      while ((await reopened.outbox.unsigned()).isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(await readComplete(reopened), expected);
      await close(reopened);
    });
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('a write that was cut off leaves the earlier reports', () async {
    final storage = await open('app');
    final first = await saveSos(storage);
    final sizeBefore = file('app', 'rescuemesh.sqlite-wal').lengthSync();
    await saveSos(storage);
    final complete = file('app', 'rescuemesh.sqlite-wal').readAsBytesSync();

    final random = Random(7);
    for (var i = 0; i < 24; i++) {
      final cut = sizeBefore + random.nextInt(complete.length - sizeBefore);
      final copy = copyFiles('app');
      file(copy, 'rescuemesh.sqlite-wal').writeAsBytesSync([
        ...complete.take(cut),
        // Some file systems fill the lost part with something else.
        if (i.isOdd)
          for (var n = cut; n < complete.length; n++) random.nextInt(256),
      ]);
      final reopened = await open(copy);
      expect(await readComplete(reopened), {first});
      await saveSos(reopened);
      await close(reopened);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}

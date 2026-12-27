import 'dart:io';

import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:rescue/core/persistence/device_storage.dart';
import 'package:rescue/core/persistence/emergency_reserve.dart';
import 'package:rescue/core/persistence/incident_outbox.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:sqlite3/common.dart' show SqlError, SqliteException;

import '../../support/memory_secure_store.dart';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('reserve-test'));
  tearDown(() => directory.deleteSync(recursive: true));

  File file() => File(p.join(directory.path, 'reserve.bin'));

  test('holds space, and fills up again after an interrupted write', () async {
    final reserve = EmergencyReserve(file(), size: 64 * 1024);
    expect(await reserve.isFilled, isFalse);

    file().writeAsBytesSync([1, 2, 3]);
    await reserve.fill();
    expect(file().lengthSync(), 64 * 1024);
    expect(await reserve.isFilled, isTrue);

    final content = file().readAsBytesSync();
    await reserve.fill();
    expect(file().readAsBytesSync(), content);
  });

  test('is only given up when the phone is full', () async {
    final reserve = EmergencyReserve(file(), size: 1024);
    await reserve.fill();

    var calls = 0;
    await expectLater(
      reserve.guard(() async {
        calls++;
        throw StateError('something else');
      }),
      throwsStateError,
    );
    expect(calls, 1);
    expect(await reserve.isFilled, isTrue);
  });

  test('fails after one more try when nothing helps', () async {
    final reserve = EmergencyReserve(file(), size: 1024);
    await reserve.fill();

    var calls = 0;
    Future<void> save() => reserve.guard(() async {
      calls++;
      throw _full;
    });
    await expectLater(save(), throwsA(isA<SqliteException>()));
    expect(calls, 2);
    await expectLater(save(), throwsA(isA<SqliteException>()));
    expect(calls, 3);
  });

  group('with a full phone', () {
    late DeviceStorage storage;
    setUp(() async {
      storage = await openDeviceStorage(
        supportDirectory: directory,
        secureStore: MemorySecureStore(),
        isExercise: true,
      );
    });
    tearDown(() => storage.close());

    test('an SOS is saved once, as soon as there is room', () async {
      Future<QueuedIncident> save() => storage.outbox.queue(
        payloadType: PayloadType.sosCreated,
        priority: MessagePriority.critical,
        // Larger than the free pages of a new database.
        details: {'language': 'am', 'filler': 'x' * 200000},
      );
      // The real error of a full database, raised in its own isolate. SQLite
      // then ends the transaction by itself.
      await storage.database.customStatement('PRAGMA max_page_count = 1');
      expect(await storage.reserve.isFilled, isTrue);
      await expectLater(save(), throwsA(isA<CouldNotRollBackException>()));
      expect(await storage.reserve.isFilled, isFalse);
      expect(await storage.messages.incidentMessages(), isEmpty);

      final other = EmergencyReserve(file(), size: 1024);
      await other.fill();
      var tries = 0;
      final queued = await other.guard(() async {
        if (++tries == 2) {
          await storage.database.customStatement(
            'PRAGMA max_page_count = 1000000',
          );
        }
        return save();
      });
      expect(tries, 2);
      final messages = await storage.messages.incidentMessages();
      expect(messages.single.incidentId, queued.incidentId);
    });

    test('the outbox gives up the space by itself', () async {
      var tries = 0;
      final queued = await storage.outbox.queue(
        payloadType: PayloadType.sosCreated,
        priority: MessagePriority.critical,
        details: const {'language': 'am'},
        alsoStore: (_, _) async {
          if (++tries == 1) throw _full;
        },
      );

      expect(tries, 2);
      expect(await storage.reserve.isFilled, isFalse);
      final messages = await storage.messages.incidentMessages();
      expect(messages.single.incidentId, queued.incidentId);
    });
  });
}

final _full = SqliteException(
  extendedResultCode: SqlError.SQLITE_FULL,
  message: 'database or disk is full',
);

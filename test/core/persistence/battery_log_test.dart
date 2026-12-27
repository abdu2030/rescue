import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/persistence/battery_log.dart';
import 'package:rescue/core/persistence/local_database.dart';

void main() {
  final start = DateTime.utc(2026, 8, 7, 12);
  late RescueMeshDatabase database;
  late BatteryLog log;
  setUp(() {
    database = RescueMeshDatabase.memory();
    log = BatteryLog(database);
  });
  tearDown(() => database.close());

  Future<void> record(int minute, int percent, {bool isCharging = false}) =>
      log.record(
        percent: percent,
        isCharging: isCharging,
        now: start.add(Duration(minutes: minute)),
      );

  Future<int> count() async =>
      (await database
              .customSelect('SELECT count(*) AS n FROM battery_samples')
              .getSingle())
          .read<int>('n');

  test('measures the use while the app was open', () async {
    for (var minute = 0; minute <= 60; minute += 10) {
      await record(minute, 80 - minute ~/ 10);
    }
    expect(await log.use(), (
      percentPerHour: 6.0,
      measured: const Duration(hours: 1),
    ));
  });

  test('says nothing after a short time', () async {
    await record(0, 80);
    await record(10, 79);
    expect(await log.use(), isNull);
  });

  test('leaves out charging and the time when the app was closed', () async {
    for (final (minute, percent) in [(0, 50), (10, 49), (20, 48), (30, 47)]) {
      await record(minute, percent);
    }
    await record(300, 20);
    await record(310, 20, isCharging: true);
    await record(320, 30, isCharging: true);
    expect(await log.use(), (
      percentPerHour: 6.0,
      measured: const Duration(minutes: 30),
    ));
  });

  test(
    'stores one level in ten minutes, and each change of charging',
    () async {
      await record(0, 50);
      await record(1, 50);
      await record(5, 49);
      expect(await count(), 1);
      await record(6, 49, isCharging: true);
      expect(await count(), 2);
      await record(16, 52, isCharging: true);
      expect(await count(), 3);
    },
  );

  test('forgets old levels and levels from a wrong clock', () async {
    await record(0, 50);
    await record(60 * 24 * 365, 50);
    expect(await count(), 1);
    await record(20, 48);
    expect(await count(), 1);
  });
}

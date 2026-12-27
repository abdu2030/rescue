import 'package:drift/drift.dart';

import 'local_database.dart';

typedef BatteryUse = ({double percentPerHour, Duration measured});

/// Records the battery level while the app is open, to see how much it uses.
class BatteryLog {
  const BatteryLog(this._database);

  static const _interval = Duration(minutes: 10);
  static const _keepFor = Duration(days: 7);

  /// Two levels further apart than this say nothing: the app was closed.
  static const _longestGap = Duration(minutes: 20);
  static const _shortestMeasurement = Duration(minutes: 30);

  final RescueMeshDatabase _database;

  /// Can be called often. Stores a level every ten minutes, and whenever
  /// charging starts or stops.
  Future<void> record({
    required int percent,
    required bool isCharging,
    required DateTime now,
  }) async {
    // Levels from the future are left over from a clock that was wrong.
    await _database.customStatement(
      'DELETE FROM battery_samples WHERE recorded_at < ?1 OR recorded_at > ?2',
      [_encode(now.subtract(_keepFor)), _encode(now)],
    );
    await _database.customStatement(
      '''
        INSERT OR IGNORE INTO battery_samples (recorded_at, percent, is_charging)
        SELECT ?1, ?2, ?3 WHERE NOT EXISTS (
          SELECT 1 FROM (
            SELECT * FROM battery_samples ORDER BY recorded_at DESC LIMIT 1
          ) WHERE recorded_at > ?4 AND is_charging = ?3
        )
      ''',
      [
        _encode(now),
        percent,
        isCharging ? 1 : 0,
        _encode(now.subtract(_interval)),
      ],
    );
  }

  /// How fast the battery of the whole phone emptied while the app was open.
  /// Null until there is enough to say it.
  Future<BatteryUse?> use() async {
    final rows = await _database
        .customSelect('SELECT * FROM battery_samples ORDER BY recorded_at')
        .get();
    var used = 0;
    var measured = Duration.zero;
    for (var i = 1; i < rows.length; i++) {
      final (from, to) = (rows[i - 1], rows[i]);
      final time = _time(to).difference(_time(from));
      final drop = from.read<int>('percent') - to.read<int>('percent');
      final wasCharging =
          from.read<bool>('is_charging') || to.read<bool>('is_charging');
      if (wasCharging || drop < 0 || time > _longestGap) continue;
      used += drop;
      measured += time;
    }
    if (measured < _shortestMeasurement) return null;
    return (
      percentPerHour: used * Duration.secondsPerHour / measured.inSeconds,
      measured: measured,
    );
  }

  static DateTime _time(QueryRow row) =>
      DateTime.parse(row.read<String>('recorded_at'));

  static String _encode(DateTime time) => time.toUtc().toIso8601String();
}

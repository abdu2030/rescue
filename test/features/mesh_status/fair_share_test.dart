import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/domain/fair_share.dart';

import '../../support/fake_message_stock.dart';

void main() {
  final start = DateTime.utc(2026, 12, 30, 12);
  DateTime after(Duration time) => start.add(time);

  test('a phone gets its share again after a minute', () {
    final limit = HandoverLimit();
    expect(limit.pause(start), Duration.zero);
    for (var i = 0; i < 150; i++) {
      limit.count(start);
    }
    final later = after(const Duration(seconds: 50));
    limit.count(later);
    expect(limit.left(later), HandoverLimit.perMinute - 151);
    expect(limit.pause(later), const Duration(seconds: 10));
    final next = after(const Duration(minutes: 1));
    expect(limit.left(next), HandoverLimit.perMinute);
    // Nobody waits for hours because the clock was set back.
    final before = start.subtract(const Duration(hours: 3));
    expect(limit.left(before), HandoverLimit.perMinute);
  });

  test('a refused message pauses twice as long each time', () {
    final pauses = RefusalPauses();
    final item = stockItem('x');
    bool isPaused(DateTime now, {String deviceId = 'dev'}) =>
        pauses.contains(item, deviceId: deviceId, now: now);
    var now = start;
    for (final minutes in [15, 30, 60, 120, 240, 480, 480]) {
      pauses.add(item, deviceId: 'dev', now: now);
      expect(isPaused(now.add(Duration(minutes: minutes - 1))), isTrue);
      now = now.add(Duration(minutes: minutes));
      expect(isPaused(now), isFalse);
    }
    pauses.add(item, deviceId: 'dev', now: now);
    expect(isPaused(now, deviceId: 'other'), isFalse);
    expect(isPaused(start), isFalse, reason: 'the clock was set back');
  });

  test('strangers do not fill the memory', () {
    final pauses = RefusalPauses();
    final item = stockItem('x');
    for (var i = 0; i < 2001; i++) {
      pauses.add(item, deviceId: '$i', now: start);
    }
    bool has(String deviceId) =>
        pauses.contains(item, deviceId: deviceId, now: start);
    expect((has('0'), has('1'), has('2000')), (false, true, true));
  });
}

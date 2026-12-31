import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/mesh_status/domain/fair_share.dart';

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
}

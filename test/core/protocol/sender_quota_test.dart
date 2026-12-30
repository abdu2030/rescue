import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/sender_quota.dart';

void main() {
  final start = DateTime.utc(2026, 12, 30);
  DateTime at(num hours) => start.add(Duration(minutes: (hours * 60).round()));

  /// When a report leaves that is written after these, in hours.
  num leaves(List<num> earlier, num now) =>
      SenderQuota.reportLeaves([
        for (final hours in earlier) at(hours),
      ], at(now)).difference(start).inMinutes /
      60;

  test('five reports leave at once, and the sixth after a day', () {
    expect(leaves([], 2), 2);
    expect(leaves([0, 1, 1, 1], 2), 2);
    expect(leaves([0, 1, 1, 1, 1], 2), 24);
    // The next one waits for the second one.
    expect(leaves([0, 1, 1, 1, 1, 2], 2), 25);
    expect(leaves([0, 1, 1, 1, 1], 30), 30);
  });

  test('never more than five leave within 24 hours', () {
    final written = <num>[for (var i = 0; i < 15; i++) i / 10];
    final left = [
      for (var i = 0; i < 15; i++) leaves(written.sublist(0, i), written[i]),
    ];
    for (var i = 5; i < 15; i++) {
      final minutes = ((left[i] - left[i - 5]) * 60).round();
      expect(minutes, greaterThanOrEqualTo(24 * 60));
    }
    // As many as other phones carry, before the first one expires.
    expect(left.last, lessThan(72));
  });
}

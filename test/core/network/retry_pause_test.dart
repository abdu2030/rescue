import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/retry_pause.dart';

import '../../support/no_chance.dart';

/// Chance at one of its ends.
class _Chance extends NoChance {
  _Chance(this.value);

  final double value;

  @override
  double nextDouble() => value;
}

void main() {
  Duration lengthOf(
    RetryPause pause, {
    Duration? asked,
    bool isLongest = false,
  }) {
    pause.begin(() {}, asked: asked, isLongest: isLongest);
    final length = pause.endsAt!.difference(DateTime(2026));
    pause.end();
    return length;
  }

  RetryPause pauseWith(Random random, {int failures = 0}) => RetryPause(
    clock: () => DateTime(2026),
    random: random,
    failures: failures,
  );

  testWidgets('doubles, but never gets too long', (tester) async {
    final pause = pauseWith(NoChance());
    expect(
      [for (var i = 0; i < 8; i++) lengthOf(pause).inSeconds],
      [15, 30, 60, 120, 240, 480, 900, 900],
    );
    expect(pause.failures, 8);
    pause.forgetFailures();
    expect(lengthOf(pause), RetryPause.first);
    expect(lengthOf(pause, isLongest: true), RetryPause.longest);
    // A phone that never reached anything.
    expect(lengthOf(pauseWith(NoChance(), failures: 5000)).inSeconds, 900);
  });

  testWidgets('phones do not all come back at once', (tester) async {
    expect(lengthOf(pauseWith(_Chance(0))).inSeconds, 12);
    expect(lengthOf(pauseWith(_Chance(1))).inSeconds, 18);
  });

  testWidgets('waits as long as the server asks, within reason', (
    tester,
  ) async {
    for (final (asked, length) in [
      (const Duration(seconds: 2), const Duration(seconds: 15)),
      (const Duration(minutes: 3), const Duration(minutes: 3)),
      (const Duration(days: 3), const Duration(minutes: 15)),
    ]) {
      expect(lengthOf(pauseWith(NoChance()), asked: asked), length);
    }
  });

  testWidgets('calls once when it is over', (tester) async {
    final pause = pauseWith(NoChance());
    var calls = 0;
    pause.begin(() => calls++);
    pause.begin(() => calls++);
    expect(pause.isOn, isTrue);
    await tester.pump(const Duration(seconds: 30));
    expect((calls, pause.isOn, pause.endsAt), (1, false, null));
    await tester.pump(const Duration(hours: 1));
    expect(calls, 1);

    pause.begin(() => calls++);
    pause.end();
    await tester.pump(const Duration(hours: 1));
    expect((calls, pause.isOn), (1, false));
  });
}

import 'dart:async';
import 'dart:math';

/// Leaves a server alone after a problem, for longer each time.
class RetryPause {
  /// [failures] is how often it did not work already, for example while the app
  /// was closed.
  RetryPause({
    DateTime Function() clock = DateTime.now,
    Random? random,
    int failures = 0,
  }) : _clock = clock,
       _random = random ?? Random(),
       _failures = failures;

  static const first = Duration(seconds: 15);
  static const longest = Duration(minutes: 15);

  final DateTime Function() _clock;
  final Random _random;
  Timer? _timer;

  int get failures => _failures;
  int _failures;

  /// Null while nothing has to wait.
  DateTime? get endsAt => _endsAt;
  DateTime? _endsAt;

  bool get isOn => _timer != null;

  /// Calls [onEnd] when it is over. The server may have [asked] for a time.
  void begin(void Function() onEnd, {Duration? asked, bool isLongest = false}) {
    _failures++;
    final doubled = first * pow(2, min(_failures - 1, 10)).toInt();
    var length = isLongest || doubled > longest ? longest : doubled;
    // Not all phones come back at once after the server had a problem.
    length *= 0.8 + _random.nextDouble() * 0.4;
    if (asked != null && asked > length) {
      length = asked < longest ? asked : longest;
    }
    _timer?.cancel();
    _timer = Timer(length, () {
      end();
      onEnd();
    });
    _endsAt = _clock().add(length);
  }

  void end() {
    _timer?.cancel();
    _timer = null;
    _endsAt = null;
  }

  /// The next pause is a short one again.
  void forgetFailures() => _failures = 0;
}

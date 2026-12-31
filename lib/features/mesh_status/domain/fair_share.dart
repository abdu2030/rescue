/// How many messages one phone may hand over, also when it connects again.
/// Checking a signature takes a cheap phone a tenth of a second.
class HandoverLimit {
  static const perMinute = 200;

  /// Of these, only for what the other phone calls urgent.
  static const forUrgent = 20;

  static const _minute = Duration(minutes: 1);

  /// Messages that were on their way already when this phone said that it does
  /// not need them any more.
  static const _crossed = 20;

  DateTime? _since;
  int _count = 0;

  void count(DateTime now) {
    if (isUnused(now)) {
      _since = now;
      _count = 0;
    }
    _count++;
  }

  int left(DateTime now) => isUnused(now) ? perMinute : perMinute - _count;

  /// A phone gives only what it was asked for, so none that keeps the rules gets
  /// this far.
  bool isBroken(DateTime now) => left(now) <= -_crossed;

  /// Until there are [perMinute] again.
  Duration pause(DateTime now) =>
      isUnused(now) ? Duration.zero : _minute - now.difference(_since!);

  /// Also when the clock was set back.
  bool isUnused(DateTime now) => switch (_since) {
    null => true,
    final since => now.isBefore(since) || now.difference(since) >= _minute,
  };
}

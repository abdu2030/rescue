import 'dart:math';

import 'message_stock.dart';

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

/// Which messages need not go between this phone and another one for a while,
/// because it refused them, or because its copy could not travel on either. It is
/// asked again later, and other phones are not concerned.
class RefusalPauses {
  static const _first = Duration(minutes: 15);
  static const _longest = Duration(hours: 8);

  /// More are never needed, and strangers must not fill the memory.
  static const _most = 2000;

  final _pauses =
      <(String, String, String), ({DateTime until, Duration length})>{};

  void add({
    required String keyId,
    required String messageId,
    required String deviceId,
    required DateTime now,
  }) {
    final key = (deviceId, keyId, messageId);
    final before = _pauses.remove(key)?.length;
    final length = before == null
        ? _first
        : Duration(minutes: min(before.inMinutes * 2, _longest.inMinutes));
    _pauses[key] = (until: now.add(length), length: length);
    if (_pauses.length > _most) _pauses.remove(_pauses.keys.first);
  }

  bool contains(
    NamedMessage item, {
    required String deviceId,
    required DateTime now,
  }) {
    final pause = _pauses[(deviceId, item.keyId, item.messageId)];
    if (pause == null) return false;
    final rest = pause.until.difference(now);
    // Longer than the whole pause means that the clock was set back.
    return rest > Duration.zero && rest <= pause.length;
  }
}

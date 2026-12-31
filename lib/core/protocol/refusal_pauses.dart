import 'dart:math';

/// Something that a signed message names.
abstract interface class NamedMessage {
  /// The key that signed it. Together with [messageId] it names one message.
  String get keyId;
  String get messageId;
}

/// Which messages need not go between this phone and another device for a while,
/// because it refused them, or because its copy could not travel on either. It is
/// asked again later, and other devices are not concerned.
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

import 'dart:typed_data';

/// Somebody changed a message, it does not belong to this conversation, or it
/// came at the wrong time.
class SessionBrokenException implements Exception {
  const SessionBrokenException();
}

/// One conversation with another phone that nobody else can read or change.
///
/// The first three messages agree on the keys: one from the phone that is first,
/// one from the other, and one more from the first. The first one of them can be
/// read by everybody. Nobody can read a conversation with what is on one of the
/// phones later.
///
/// It proves nothing about who the other phone is.
abstract interface class SecureSession {
  /// Made for this conversation only. The other phone gets it.
  Uint8List get ownKey;

  /// What to send, so that only the other phone can read [text]. Throws a
  /// [SessionBrokenException] when it is not the turn of this phone.
  Future<Uint8List> write(List<int> text);

  /// What the other phone wrote. Throws a [SessionBrokenException].
  Future<Uint8List> read(Uint8List message);

  /// [otherKey] is the [ownKey] of the other phone, once it has sent it. Only
  /// these two phones know the [fingerprint], which is different for each
  /// conversation. It exists as soon as they agreed on the keys.
  Future<({Uint8List? otherKey, Uint8List? fingerprint})> facts();

  /// Forgets the keys.
  Future<void> close();
}

abstract interface class SecureSessions {
  /// Two phones only understand each other with the same [binding].
  Future<SecureSession> open({
    required bool isFirst,
    required List<int> binding,
  });
}

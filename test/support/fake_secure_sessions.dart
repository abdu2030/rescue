import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:rescue_mesh_transport/secure_session.dart';

/// Conversations with the rules of the real ones, but without any secret.
///
/// Every message carries a hash over everything that was said before it, so that
/// a changed, repeated or foreign message is noticed.
class FakeSecureSessions implements SecureSessions {
  FakeSecureSessions(this.phone);

  /// Makes the keys of this phone different from those of others.
  final String phone;
  final opened = <FakeSecureSession>[];
  bool isBroken = false;

  /// Conversations that nobody closed.
  int get stillOpen => opened.where((session) => !session.isClosed).length;

  @override
  Future<FakeSecureSession> open({
    required bool isFirst,
    required List<int> binding,
  }) async {
    if (isBroken) throw const SessionBrokenException();
    final key = _hash([...utf8.encode('$phone ${opened.length}')]);
    final session = FakeSecureSession(key, isFirst: isFirst, binding: binding);
    opened.add(session);
    return session;
  }
}

class FakeSecureSession implements SecureSession {
  FakeSecureSession(
    this.ownKey, {
    required bool isFirst,
    required List<int> binding,
  }) : _isMyTurn = isFirst,
       _said = _hash(binding);

  static const _agreedAfter = 3;

  @override
  final Uint8List ownKey;
  bool isClosed = false;

  Uint8List _said;
  bool _isMyTurn;
  int _messages = 0;
  Uint8List? _otherKey;
  Uint8List? _fingerprint;

  @override
  Future<Uint8List> write(List<int> text) async {
    if (!_isMyTurn && _messages < _agreedAfter) {
      throw const SessionBrokenException();
    }
    final message = [...ownKey, ...text];
    return Uint8List.fromList([...message, ..._remember(message)]);
  }

  @override
  Future<Uint8List> read(Uint8List message) async {
    if (message.length < 64) throw const SessionBrokenException();
    final content = message.sublist(0, message.length - 32);
    final expected = _hash([..._said, ...content]);
    if ('$expected' != '${message.sublist(message.length - 32)}') {
      throw const SessionBrokenException();
    }
    _remember(content);
    // Nobody knows the other phone after its first message, as in the real one.
    if (_messages > 1) _otherKey = content.sublist(0, 32);
    return content.sublist(32);
  }

  Uint8List _remember(List<int> message) {
    _said = _hash([..._said, ...message]);
    _isMyTurn = !_isMyTurn;
    if (++_messages == _agreedAfter) _fingerprint = _said;
    return _said;
  }

  @override
  Future<({Uint8List? otherKey, Uint8List? fingerprint})> facts() async =>
      (otherKey: _otherKey, fingerprint: _fingerprint);

  @override
  Future<void> close() async => isClosed = true;
}

Uint8List _hash(List<int> data) =>
    Uint8List.fromList(sha256.convert(data).bytes);

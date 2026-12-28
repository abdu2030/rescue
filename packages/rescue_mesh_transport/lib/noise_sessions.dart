import 'package:flutter/services.dart';

import 'secure_session.dart';

export 'secure_session.dart';

/// Noise_XX_25519_ChaChaPoly_SHA256 with the library Noise-Java.
class NoiseSessions implements SecureSessions {
  const NoiseSessions();

  static const _channel = MethodChannel('org.rescuemesh.session');

  @override
  Future<SecureSession> open({
    required bool isFirst,
    required List<int> binding,
  }) async {
    final opened = await _call<Map<Object?, Object?>>('open', {
      'isFirst': isFirst,
      'binding': Uint8List.fromList(binding),
    });
    return _NoiseSession(opened!['id']! as int, opened['key']! as Uint8List);
  }

  static Future<T?> _call<T>(String method, Map<String, Object?> values) async {
    try {
      return await _channel.invokeMethod<T>(method, values);
    } on PlatformException {
      throw const SessionBrokenException();
    }
  }
}

class _NoiseSession implements SecureSession {
  const _NoiseSession(this._id, this.ownKey);

  final int _id;

  @override
  final Uint8List ownKey;

  @override
  Future<Uint8List> write(List<int> text) => _convert('write', text);

  @override
  Future<Uint8List> read(Uint8List message) => _convert('read', message);

  Future<Uint8List> _convert(String method, List<int> data) async {
    final converted = await NoiseSessions._call<Uint8List>(method, {
      'id': _id,
      'data': Uint8List.fromList(data),
    });
    return converted!;
  }

  @override
  Future<({Uint8List? otherKey, Uint8List? fingerprint})> facts() async {
    final facts = await NoiseSessions._call<Map<Object?, Object?>>('facts', {
      'id': _id,
    });
    return (
      otherKey: facts!['otherKey'] as Uint8List?,
      fingerprint: facts['fingerprint'] as Uint8List?,
    );
  }

  @override
  Future<void> close() => NoiseSessions._call<void>('close', {'id': _id});
}

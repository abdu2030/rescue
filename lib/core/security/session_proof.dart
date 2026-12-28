import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'device_identity.dart';
import 'weak_keys.dart';

/// Shows another phone which device this is.
///
/// The device key signs the key that this phone uses for one conversation, as
/// the Noise handshake of libp2p does it. Nobody else can use the proof, because
/// the conversation only works for the phone that has the secret of that key.
class SessionProver {
  const SessionProver(this._identities);

  final DeviceIdentityRepository _identities;

  /// The public device key, and the signature.
  static const length = _keyLength + _signatureLength;
  static const _keyLength = 32;
  static const _signatureLength = 64;

  /// Keeps this signature apart from the one of a message.
  static const _purpose = 'rescuemesh-session-key-v1:';

  /// Throws when this phone has no usable key.
  Future<Uint8List> prove(List<int> sessionKey) async {
    await _identities.loadOrCreate();
    final material = await _identities.readKeyMaterialForSigning();
    if (material == null) throw StateError('This phone has no signing key.');
    final publicKey = _decode(material.identity.publicKey);
    final signature = await Ed25519().sign(
      _signedText(sessionKey),
      keyPair: SimpleKeyPairData(
        _decode(material.signingSeedBase64Url),
        publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
        type: KeyPairType.ed25519,
      ),
    );
    return Uint8List.fromList([...publicKey, ...signature.bytes]);
  }

  /// The device that made [proof] for [sessionKey]. Null when it is wrong.
  ///
  /// This does not say who the person is. Everybody can make a new device key.
  Future<DeviceIdentity?> check(
    Uint8List proof, {
    required List<int> sessionKey,
    required DateTime now,
  }) async {
    if (proof.length != length) return null;
    final publicKey = proof.sublist(0, _keyLength);
    if (isWeakPublicKey(publicKey)) return null;
    try {
      final isValid = await Ed25519().verify(
        _signedText(sessionKey),
        signature: Signature(
          proof.sublist(_keyLength),
          publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
        ),
      );
      if (!isValid) return null;
    } on Object {
      // A key that is no key is a wrong proof, not a crash.
      return null;
    }
    final other = DeviceIdentity.fromPublicKey(publicKey, createdAt: now);
    // Somebody sends back what this phone says.
    final own = await _identities.loadOrCreate();
    return other.deviceId == own.deviceId ? null : other;
  }

  static List<int> _signedText(List<int> sessionKey) => [
    ...utf8.encode(_purpose),
    ...sessionKey,
  ];

  static List<int> _decode(String value) =>
      base64Url.decode(base64Url.normalize(value));
}

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../protocol/message_envelope.dart';
import 'device_identity.dart';
import 'weak_keys.dart';

/// Signs messages with the key of this phone.
class DeviceEnvelopeSigner {
  const DeviceEnvelopeSigner(this._identities);

  final DeviceIdentityRepository _identities;

  Future<DeviceIdentity> identity() => _identities.loadOrCreate();

  /// Throws when this phone has no usable signing key.
  Future<MessageEnvelope> sign(EnvelopeContent content) =>
      signJson(content.toJson());

  /// The same for the signed part of an envelope that exists already.
  Future<MessageEnvelope> signJson(Map<String, Object?> json) async {
    final material = await _material();
    if (material.identity.deviceId !=
        (json['logicalClock']! as Map)['nodeId']) {
      throw StateError('The signing key changed while a message was written.');
    }
    return MessageEnvelope(
      content: json,
      signature: await _sign(json, material),
    );
  }

  /// For something that is no message and says so in itself.
  Future<EnvelopeSignature> signatureOf(Map<String, Object?> json) async {
    await identity();
    return _sign(json, await _material());
  }

  Future<DeviceKeyMaterial> _material() async =>
      await _identities.readKeyMaterialForSigning() ??
      (throw StateError('This phone has no signing key.'));

  static Future<EnvelopeSignature> _sign(
    Map<String, Object?> json,
    DeviceKeyMaterial material,
  ) async {
    final signature = await Ed25519().sign(
      signingInputFor(json),
      keyPair: SimpleKeyPairData(
        base64Url.decode(material.signingSeedBase64Url),
        publicKey: SimplePublicKey(
          _decode(material.identity.publicKey),
          type: KeyPairType.ed25519,
        ),
        type: KeyPairType.ed25519,
      ),
    );
    return EnvelopeSignature(
      keyId: material.identity.keyId,
      publicKey: material.identity.publicKey,
      value: base64Url.encode(signature.bytes).replaceAll('=', ''),
    );
  }
}

/// Whether the message is unchanged and comes from the device it names.
///
/// This does not say who the person is or that the content is true.
Future<bool> hasValidSignature(MessageEnvelope envelope) async {
  final signer = await signerOf(envelope.content, envelope.signature);
  final clock = envelope.content['logicalClock'];
  return signer != null && clock is Map && clock['nodeId'] == signer;
}

/// The device that signed exactly this, or null when the signature is wrong.
Future<String?> signerOf(
  Map<String, Object?> content,
  EnvelopeSignature signature,
) async {
  try {
    final publicKey = _decode(signature.publicKey);
    if (isWeakPublicKey(publicKey)) return null;
    final sender = DeviceIdentity.fromPublicKey(
      publicKey,
      createdAt: DateTime.utc(1970),
    );
    if (signature.keyId != sender.keyId) return null;
    final isValid = await Ed25519().verify(
      signingInputFor(content),
      signature: Signature(
        _decode(signature.value),
        publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
      ),
    );
    return isValid ? sender.deviceId : null;
  } on Object {
    // Malformed input from outside is an invalid signature, not a crash.
    return null;
  }
}

List<int> _decode(String value) => base64Url.decode(base64Url.normalize(value));

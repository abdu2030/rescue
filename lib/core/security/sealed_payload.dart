import 'dart:convert';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';

import '../protocol/canonical_json.dart';
import '../protocol/compact_form.dart';
import '../protocol/message_envelope.dart';
import 'envelope_signing.dart';

/// The key with which phones lock reports for a coordination centre. Only the
/// centre has the secret half.
class CentreKey {
  CentreKey({required this.organisationId, required String publicKey})
    : bytes = base64Url.decode(base64Url.normalize(publicKey));

  final String organisationId;

  /// The public half, for X25519.
  final List<int> bytes;

  String get keyId {
    final fingerprint = '${hash.sha256.convert(bytes)}'.substring(0, 16);
    return 'key_${organisationId}_x25519_$fingerprint';
  }
}

/// Encrypts a message for [key] and signs the locked copy. Phones that carry it
/// can check who wrote it and that nobody changed it, but cannot read it.
///
/// [content] is the signed part of the envelope. All of it is bound to the sealed
/// text, so nobody can put that into an envelope of their own.
///
/// What is [readable] travels next to the sealed text. The signature covers both.
Future<SignedMessage> sealFor(
  CentreKey key, {
  required DeviceEnvelopeSigner signer,
  required Map<String, Object?> content,
  required Map<String, Object?> payload,
  Map<String, Object?>? readable,
  SimpleKeyPair? ephemeralKey,
}) async {
  final bound = {
    ...content,
    'encryption': {
      'mode': sealedMode,
      'keyId': key.keyId,
      'recipients': [
        {'type': 'organisation', 'id': key.organisationId},
      ],
    },
  }..remove('payloadHash');
  final sealed = await hpkeSeal(
    _padded(utf8.encode(canonicalizeJson(payload))),
    publicKey: key.bytes,
    info: utf8.encode('rescuemesh-seal-v1'),
    bound: utf8.encode(canonicalizeJson(bound)),
    ephemeralKey: ephemeralKey ?? await X25519().newKeyPair(),
  );
  final text = base64Url.encode(sealed).replaceAll('=', '');
  final travelling = readable == null ? text : {...readable, 'sealed': text};
  return (
    envelope: await signer.signJson({
      ...bound,
      'payloadHash': payloadHashJson(payloadHashOf(travelling)),
    }),
    payload: travelling,
  );
}

const _block = 128;

/// Encryption does not hide the length, and the answer "trapped" is shorter than
/// "cannotMoveHurt". JSON ignores spaces at the end.
List<int> _padded(List<int> text) => [
  ...text,
  ...List.filled(-text.length % _block, 0x20),
];

/// HPKE (RFC 9180) for one message, in base mode, with X25519, HKDF-SHA256, and
/// ChaCha20-Poly1305. Returns the new public key and the encrypted text.
Future<List<int>> hpkeSeal(
  List<int> text, {
  required List<int> publicKey,
  required List<int> info,
  required List<int> bound,
  required SimpleKeyPair ephemeralKey,
}) async {
  final ownKey = (await ephemeralKey.extractPublicKey()).bytes;
  final shared = await X25519().sharedSecretKey(
    keyPair: ephemeralKey,
    remotePublicKey: SimplePublicKey(publicKey, type: KeyPairType.x25519),
  );

  const kem = _Labels([0x4b, 0x45, 0x4d, 0, 0x20]);
  final secret = kem.expand(
    kem.extract(const [], 'eae_prk', await shared.extractBytes()),
    'shared_secret',
    [...ownKey, ...publicKey],
    32,
  );

  const suite = _Labels([0x48, 0x50, 0x4b, 0x45, 0, 0x20, 0, 1, 0, 3]);
  const baseMode = 0;
  final context = [
    baseMode,
    ...suite.extract(const [], 'psk_id_hash', const []),
    ...suite.extract(const [], 'info_hash', info),
  ];
  final schedule = suite.extract(secret, 'secret', const []);
  final box = await Chacha20.poly1305Aead().encrypt(
    text,
    secretKey: SecretKeyData(suite.expand(schedule, 'key', context, 32)),
    nonce: suite.expand(schedule, 'base_nonce', context, 12),
    aad: bound,
  );
  return [...ownKey, ...box.cipherText, ...box.mac.bytes];
}

/// HKDF-SHA256 with the labels of HPKE.
class _Labels {
  const _Labels(this._suite);

  final List<int> _suite;

  List<int> extract(List<int> salt, String label, List<int> input) =>
      _hmac(salt, [..._label(label), ...input]);

  /// One round is enough for up to 32 bytes.
  List<int> expand(List<int> key, String label, List<int> info, int length) =>
      _hmac(key, [0, length, ..._label(label), ...info, 1]).sublist(0, length);

  List<int> _label(String label) => [
    ...utf8.encode('HPKE-v1'),
    ..._suite,
    ...utf8.encode(label),
  ];

  static List<int> _hmac(List<int> key, List<int> text) =>
      hash.Hmac(hash.sha256, key).convert(text).bytes;
}

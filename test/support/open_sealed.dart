import 'dart:convert';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/security/sealed_payload.dart';

/// A coordination centre that everybody can pretend to be.
class TestCentre {
  TestCentre._(this._keys, this.key);

  static Future<TestCentre> create({
    String label = 'rescuemesh test centre',
    String organisationId = 'org_addis_field_exercise',
  }) async {
    final keys = await X25519().newKeyPairFromSeed(_hash(label));
    final public = (await keys.extractPublicKey()).bytes;
    return TestCentre._(
      keys,
      CentreKey(
        organisationId: organisationId,
        publicKey: base64Url.encode(public),
      ),
    );
  }

  final SimpleKeyPair _keys;
  final CentreKey key;

  /// Written from RFC 9180 on its own, so that it does not repeat a mistake of
  /// the app. Throws when the message was changed or is for another centre.
  Future<Map<String, Object?>> open(SignedMessage message) async {
    final text = message.payload as String;
    final bytes = base64Url.decode(base64Url.normalize(text));
    final phone = bytes.sublist(0, 32);
    final agreed = await X25519().sharedSecretKey(
      keyPair: _keys,
      remotePublicKey: SimplePublicKey(phone, type: KeyPairType.x25519),
    );
    const kem = 'KEM\x00\x20';
    const suite = 'HPKE\x00\x20\x00\x01\x00\x03';
    final secret = _expand(
      kem,
      _extract(kem, '', 'eae_prk', await agreed.extractBytes()),
      'shared_secret',
      [...phone, ...key.bytes],
      32,
    );
    final context = [
      0,
      ..._extract(suite, '', 'psk_id_hash', const []),
      ..._extract(suite, '', 'info_hash', latin1.encode('rescuemesh-seal-v1')),
    ];
    final schedule = _extract(suite, latin1.decode(secret), 'secret', const []);
    final bound = {...message.envelope.content}..remove('payloadHash');
    final opened = await Chacha20.poly1305Aead().decrypt(
      SecretBox(
        bytes.sublist(32, bytes.length - 16),
        nonce: _expand(suite, schedule, 'base_nonce', context, 12),
        mac: Mac(bytes.sublist(bytes.length - 16)),
      ),
      secretKey: SecretKeyData(_expand(suite, schedule, 'key', context, 32)),
      aad: utf8.encode(canonicalizeJson(bound)),
    );
    return jsonDecode(utf8.decode(opened)) as Map<String, Object?>;
  }

  static List<int> _hash(String label) =>
      hash.sha256.convert(utf8.encode(label)).bytes;

  static List<int> _extract(
    String suite,
    String salt,
    String label,
    List<int> input,
  ) => hash.Hmac(
    hash.sha256,
    latin1.encode(salt),
  ).convert([...latin1.encode('HPKE-v1$suite$label'), ...input]).bytes;

  static List<int> _expand(
    String suite,
    List<int> key,
    String label,
    List<int> info,
    int length,
  ) => hash.Hmac(hash.sha256, key)
      .convert([0, length, ...latin1.encode('HPKE-v1$suite$label'), ...info, 1])
      .bytes
      .sublist(0, length);
}

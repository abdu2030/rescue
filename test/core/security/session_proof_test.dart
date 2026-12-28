import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/comparison_code.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/session_proof.dart';
import 'package:rescue/core/security/weak_keys.dart';

import '../../support/memory_secure_store.dart';

void main() {
  final now = DateTime.utc(2026, 12, 28);
  final sessionKey = List.generate(32, (i) => i);

  SecureStorageDeviceIdentityRepository phone() =>
      SecureStorageDeviceIdentityRepository(store: MemorySecureStore());

  Future<DeviceIdentity?> check(
    Uint8List proof, {
    List<int>? key,
    DeviceIdentityRepository? own,
  }) => SessionProver(
    own ?? phone(),
  ).check(proof, sessionKey: key ?? sessionKey, now: now);

  test('proves the device, for this conversation only', () async {
    final identities = phone();
    // Also on a phone that has no key yet.
    final proof = await SessionProver(identities).prove(sessionKey);
    expect(proof, hasLength(SessionProver.length));
    final device = await identities.loadOrCreate();
    final other = await check(proof);
    expect(other!.deviceId, device.deviceId);
    expect(other.publicKey, device.publicKey);

    expect(await check(proof, key: List.filled(32, 1)), isNull);
    // Its own words, sent back.
    expect(await check(proof, own: identities), isNull);
  });

  test('refuses a changed or damaged proof', () async {
    final proof = await SessionProver(phone()).prove(sessionKey);
    for (final place in [0, 31, 32, 63, 64, 95]) {
      final changed = Uint8List.fromList(proof)..[place] ^= 1;
      expect(await check(changed), isNull, reason: 'byte $place');
    }
    for (final length in [0, 32, 95]) {
      expect(await check(proof.sublist(0, length)), isNull);
    }
    expect(await check(Uint8List(96)), isNull);
    expect(await check(Uint8List.fromList(List.filled(96, 255))), isNull);
  });

  test('refuses the keys that fit a signature of anybody', () async {
    // An empty signature is right for about every third conversation then.
    for (var number = 0; number < 12; number++) {
      final key = List.filled(32, number);
      expect(await check(Uint8List(96), key: key), isNull);
    }
    final weak = List.filled(32, 255)..[0] = 0xec;
    for (final last in [0x7f, 0xff]) {
      expect(isWeakPublicKey([...weak.take(31), last]), isTrue);
    }
    final device = await phone().loadOrCreate();
    final own = base64Url.decode(base64Url.normalize(device.publicKey));
    expect(isWeakPublicKey(own), isFalse);
  });

  test('a signature for a message is no proof', () async {
    final identities = phone();
    await identities.loadOrCreate();
    final material = (await identities.readKeyMaterialForSigning())!;
    final keys = await Ed25519().newKeyPairFromSeed(
      base64Url.decode(material.signingSeedBase64Url),
    );
    final signature = await Ed25519().sign(sessionKey, keyPair: keys);
    final publicKey = (await keys.extractPublicKey()).bytes;
    expect(
      await check(Uint8List.fromList([...publicKey, ...signature.bytes])),
      isNull,
    );
  });

  test('the number to compare depends on everything both phones know', () {
    String code({int fingerprint = 1, int first = 2, int second = 3}) =>
        comparisonCodeFor(
          fingerprint: List.filled(32, fingerprint),
          firstNumber: List.filled(32, first),
          secondNumber: List.filled(32, second),
        );
    // Fixed, so that every version of the app shows the same number.
    expect(code(), '671652');
    expect({
      code(),
      code(fingerprint: 9),
      code(first: 9),
      code(second: 9),
    }, hasLength(4));
    final many = {for (var i = 0; i < 200; i++) code(fingerprint: i)};
    expect(many, everyElement(matches(RegExp(r'^\d{6}$'))));
    expect(many.length, greaterThan(195));
  });

  test('a promise fixes a number', () {
    final promise = promiseOf(List.filled(32, 1));
    expect(promise, hasLength(32));
    expect(promise, promiseOf(List.filled(32, 1)));
    expect(promise, isNot(promiseOf(List.filled(32, 2))));
  });
}

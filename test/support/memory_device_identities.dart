import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:rescue/core/security/device_identity.dart';

/// A real device key that is not stored.
///
/// The real store lets only one access through at a time, for the whole app. In
/// the pretended time of widget tests, the second test would wait for the first
/// one forever.
class MemoryDeviceIdentities implements DeviceIdentityRepository {
  MemoryDeviceIdentities({int seed = 0}) : _seed = _bytes(Random(seed));

  MemoryDeviceIdentities.withSeed(this._seed);

  static List<int> _bytes(Random random) => [
    for (var i = 0; i < 32; i++) random.nextInt(256),
  ];

  List<int> _seed;
  DeviceKeyMaterial? _material;

  @override
  Future<DeviceIdentity> loadOrCreate() async =>
      (await readKeyMaterialForSigning()).identity;

  @override
  Future<DeviceKeyMaterial> readKeyMaterialForSigning() async {
    if (_material case final material?) return material;
    final keys = await Ed25519().newKeyPairFromSeed(_seed);
    return _material = DeviceKeyMaterial(
      identity: DeviceIdentity.fromPublicKey(
        (await keys.extractPublicKey()).bytes,
        createdAt: DateTime.utc(2026),
      ),
      signingSeedBase64Url: base64UrlEncode(_seed),
    );
  }

  @override
  Future<void> rotateDeviceKey(DateTime now) async {
    _seed = _bytes(Random(_seed.first + 1000));
    _material = null;
  }
}

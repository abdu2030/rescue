import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.keyId,
    required this.publicKeyFingerprint,
    required this.createdAt,
  });

  final String deviceId;
  final String keyId;
  final String publicKeyFingerprint;
  final DateTime createdAt;
}

class DeviceKeyMaterial {
  const DeviceKeyMaterial({
    required this.identity,
    required this.signingSeedBase64Url,
  });

  final DeviceIdentity identity;
  final String signingSeedBase64Url;
}

abstract interface class DeviceIdentityRepository {
  Future<DeviceIdentity> loadOrCreate();

  Future<DeviceKeyMaterial?> readKeyMaterialForSigning();

  Future<void> rotateDeviceKey(DateTime now);
}

abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) {
    return _storage.write(key: key, value: value);
  }

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SecureStorageDeviceIdentityRepository
    implements DeviceIdentityRepository {
  SecureStorageDeviceIdentityRepository({
    required SecureKeyValueStore store,
    Random? random,
    DateTime Function()? clock,
  }) : _store = store,
       _random = random ?? Random.secure(),
       _clock = clock ?? DateTime.now;

  static const _deviceIdKey = 'rescuemesh.device.id';
  static const _keyIdKey = 'rescuemesh.device.key_id';
  static const _fingerprintKey = 'rescuemesh.device.public_fingerprint';
  static const _createdAtKey = 'rescuemesh.device.created_at';
  static const _signingSeedKey = 'rescuemesh.device.signing_seed';

  final SecureKeyValueStore _store;
  final Random _random;
  final DateTime Function() _clock;

  @override
  Future<DeviceIdentity> loadOrCreate() async {
    final existing = await _readIdentity();
    if (existing != null) return existing;

    await _writeNewIdentity(_clock().toUtc());
    final created = await _readIdentity();
    if (created == null) {
      throw StateError('Device identity could not be created.');
    }

    return created;
  }

  @override
  Future<DeviceKeyMaterial?> readKeyMaterialForSigning() async {
    final identity = await _readIdentity();
    final seed = await _store.read(_signingSeedKey);
    if (identity == null || seed == null) return null;

    return DeviceKeyMaterial(identity: identity, signingSeedBase64Url: seed);
  }

  @override
  Future<void> rotateDeviceKey(DateTime now) async {
    await _writeNewIdentity(now.toUtc());
  }

  Future<DeviceIdentity?> _readIdentity() async {
    final deviceId = await _store.read(_deviceIdKey);
    final keyId = await _store.read(_keyIdKey);
    final fingerprint = await _store.read(_fingerprintKey);
    final createdAtValue = await _store.read(_createdAtKey);
    if (deviceId == null ||
        keyId == null ||
        fingerprint == null ||
        createdAtValue == null) {
      return null;
    }

    return DeviceIdentity(
      deviceId: deviceId,
      keyId: keyId,
      publicKeyFingerprint: fingerprint,
      createdAt: DateTime.parse(createdAtValue).toUtc(),
    );
  }

  Future<void> _writeNewIdentity(DateTime createdAt) async {
    final signingSeed = _randomBytes(32);
    final fingerprint = sha256.convert(signingSeed).toString();
    final shortFingerprint = fingerprint.substring(0, 24);
    final deviceId = 'dev_$shortFingerprint';
    final keyId = 'key_${deviceId}_ed25519_${fingerprint.substring(24, 40)}';

    await _store.write(_signingSeedKey, base64UrlEncode(signingSeed));
    await _store.write(_fingerprintKey, fingerprint);
    await _store.write(_deviceIdKey, deviceId);
    await _store.write(_keyIdKey, keyId);
    await _store.write(_createdAtKey, createdAt.toIso8601String());
  }

  List<int> _randomBytes(int count) {
    return List<int>.generate(count, (_) => _random.nextInt(256));
  }
}

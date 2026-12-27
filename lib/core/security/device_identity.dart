import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' show Ed25519;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.keyId,
    required this.publicKey,
    required this.publicKeyFingerprint,
    required this.createdAt,
  });

  /// The ids are derived from the public key, so anyone who sees a signed
  /// message can check that it belongs to the device id it names.
  factory DeviceIdentity.fromPublicKey(
    List<int> publicKey, {
    required DateTime createdAt,
  }) {
    final fingerprint = sha256.convert(publicKey).toString();
    final deviceId = 'dev_${fingerprint.substring(0, 24)}';
    return DeviceIdentity(
      deviceId: deviceId,
      keyId: 'key_${deviceId}_ed25519_${fingerprint.substring(24, 40)}',
      publicKey: base64Url.encode(publicKey).replaceAll('=', ''),
      publicKeyFingerprint: fingerprint,
      createdAt: createdAt,
    );
  }

  final String deviceId;
  final String keyId;

  /// Unpadded base64url Ed25519 public key.
  final String publicKey;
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

/// Null when [value] is missing or damaged.
List<int>? decodeStoredBytes(String? value, {required int length}) {
  if (value == null) return null;
  try {
    final bytes = base64Url.decode(base64Url.normalize(value));
    return bytes.length == length ? bytes : null;
  } on FormatException {
    return null;
  }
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

  static const _publicKeyKey = 'rescuemesh.device.public_key';
  static const _createdAtKey = 'rescuemesh.device.created_at';
  static const _signingSeedKey = 'rescuemesh.device.signing_seed';

  /// Of the seed and of the public key.
  static const _keyLength = 32;

  final SecureKeyValueStore _store;
  final Random _random;
  final DateTime Function() _clock;

  /// Shared by all instances, because two at once could store the secret of one
  /// key with the public part of another.
  static Future<void> _lastAccess = Future.value();

  static Future<T> _oneAtATime<T>(Future<T> Function() action) {
    final result = _lastAccess.then((_) => action());
    _lastAccess = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  @override
  Future<DeviceIdentity> loadOrCreate() => _oneAtATime(_loadOrCreate);

  Future<DeviceIdentity> _loadOrCreate() async {
    final existing = await _readKeyMaterial();
    if (existing != null) return existing.identity;

    await _createIdentity();
    final created = await _readKeyMaterial();
    if (created == null) {
      throw StateError('Device identity could not be created.');
    }

    return created.identity;
  }

  @override
  Future<DeviceKeyMaterial?> readKeyMaterialForSigning() =>
      _oneAtATime(_readKeyMaterial);

  @override
  Future<void> rotateDeviceKey(DateTime now) =>
      _oneAtATime(() => _writeIdentity(_randomBytes(_keyLength), now));

  /// Keeps a seed that is already stored. Earlier versions derived the ids from
  /// the secret seed and stored no public key. Without a usable seed the phone
  /// becomes a new device, because it could not sign anything else.
  Future<void> _createIdentity() async {
    final seed = await _readBytes(_signingSeedKey);
    final createdAt = DateTime.tryParse(await _store.read(_createdAtKey) ?? '');
    await _writeIdentity(
      seed ?? _randomBytes(_keyLength),
      createdAt ?? _clock(),
    );
  }

  /// Null when a part is missing or damaged. An identity without its secret is
  /// of no use, because every SOS has to be signed.
  Future<DeviceKeyMaterial?> _readKeyMaterial() async {
    final seed = await _readBytes(_signingSeedKey);
    final publicKey = await _readBytes(_publicKeyKey);
    final createdAt = DateTime.tryParse(await _store.read(_createdAtKey) ?? '');
    if (seed == null || publicKey == null || createdAt == null) return null;

    return DeviceKeyMaterial(
      identity: DeviceIdentity.fromPublicKey(
        publicKey,
        createdAt: createdAt.toUtc(),
      ),
      signingSeedBase64Url: base64UrlEncode(seed),
    );
  }

  Future<List<int>?> _readBytes(String name) async =>
      decodeStoredBytes(await _store.read(name), length: _keyLength);

  Future<void> _writeIdentity(List<int> seed, DateTime createdAt) async {
    final keyPair = await Ed25519().newKeyPairFromSeed(seed);
    final publicKey = await keyPair.extractPublicKey();

    // An interrupted key change must not leave a public key that does not match
    // the seed, so it is removed first and written last.
    await _store.delete(_publicKeyKey);
    await _store.write(_signingSeedKey, base64UrlEncode(seed));
    await _store.write(_createdAtKey, createdAt.toUtc().toIso8601String());
    await _store.write(_publicKeyKey, base64UrlEncode(publicKey.bytes));
  }

  List<int> _randomBytes(int count) {
    return List<int>.generate(count, (_) => _random.nextInt(256));
  }
}

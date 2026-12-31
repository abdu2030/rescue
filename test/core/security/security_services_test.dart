import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/core/security/device_identity.dart';

void main() {
  group('device identity', () {
    test('creates and reuses a secure stored device identity', () async {
      final store = MemorySecureKeyValueStore();
      final repository = SecureStorageDeviceIdentityRepository(
        store: store,
        random: Random(7),
        clock: () => DateTime.utc(2026, 8, 6, 8),
      );

      final first = await repository.loadOrCreate();
      final second = await repository.loadOrCreate();
      final keyMaterial = await repository.readKeyMaterialForSigning();

      expect(first.deviceId, startsWith('dev_'));
      expect(first.keyId, startsWith('key_${first.deviceId}_ed25519_'));
      expect(second.deviceId, first.deviceId);
      expect(keyMaterial?.signingSeedBase64Url, isNotEmpty);
      expect(
        keyMaterial?.identity.publicKeyFingerprint,
        first.publicKeyFingerprint,
      );
    });

    test('derives the ids from the public key', () async {
      final repository = SecureStorageDeviceIdentityRepository(
        store: MemorySecureKeyValueStore(),
      );

      final identity = await repository.loadOrCreate();
      final fromPublicKey = DeviceIdentity.fromPublicKey(
        base64Url.decode(base64Url.normalize(identity.publicKey)),
        createdAt: identity.createdAt,
      );

      expect(fromPublicKey.deviceId, identity.deviceId);
      expect(fromPublicKey.keyId, identity.keyId);
      final seed =
          (await repository.readKeyMaterialForSigning())!.signingSeedBase64Url;
      expect(identity.publicKey, isNot(contains(seed.substring(0, 8))));
    });

    test('keeps the secret that an earlier version stored', () async {
      final seed = base64Url.encode(List.filled(32, 5));
      final store = MemorySecureKeyValueStore();
      await store.write('rescuemesh.device.signing_seed', seed);
      await store.write('rescuemesh.device.id', 'dev_old');
      await store.write(
        'rescuemesh.device.created_at',
        '2026-08-06T08:00:00.000Z',
      );
      final repository = SecureStorageDeviceIdentityRepository(store: store);

      final identity = await repository.loadOrCreate();
      final material = await repository.readKeyMaterialForSigning();

      expect(identity.createdAt, DateTime.utc(2026, 8, 6, 8));
      expect(material?.signingSeedBase64Url, seed);
    });

    test('creates one key when two parts of the app ask at once', () async {
      final store = MemorySecureKeyValueStore();
      final identities = await Future.wait([
        for (var i = 0; i < 4; i++)
          SecureStorageDeviceIdentityRepository(store: store).loadOrCreate(),
      ]);

      expect(identities.map((identity) => identity.deviceId).toSet(), [
        identities.first.deviceId,
      ]);
    });

    test('rotates key material and device identity intentionally', () async {
      final store = MemorySecureKeyValueStore();
      final repository = SecureStorageDeviceIdentityRepository(
        store: store,
        random: Random(11),
      );

      final first = await repository.loadOrCreate();
      await repository.rotateDeviceKey(DateTime.utc(2026, 8, 7));
      final rotated = await repository.loadOrCreate();

      expect(rotated.deviceId, isNot(first.deviceId));
      expect(rotated.createdAt, DateTime.utc(2026, 8, 7));
    });
  });

  group('app lock', () {
    late DateTime now;
    late UnlockResult answer;
    late AppLockController lock;
    setUp(() {
      now = DateTime.utc(2026, 8, 6, 8);
      answer = UnlockResult.unlocked;
      lock = AppLockController(
        authenticator: _Authenticator(() => answer),
        clock: () => now,
      );
    });

    test('opens only for the person of this phone', () async {
      expect(lock.isUnlocked, isFalse);
      for (final result in UnlockResult.values) {
        answer = result;
        expect(await lock.unlock(reason: 'why'), result);
        expect(lock.isUnlocked, result == UnlockResult.unlocked);
      }
    });

    test('closes after five minutes away, and not while it is used', () async {
      await lock.unlock(reason: 'why');
      now = now.add(const Duration(hours: 1));
      lock.showApp();
      expect(lock.isUnlocked, isTrue, reason: 'it was never away');

      lock.hideApp();
      now = now.add(const Duration(minutes: 4, seconds: 59));
      // Android says it more than once.
      lock
        ..hideApp()
        ..showApp();
      expect(lock.isUnlocked, isTrue);

      lock.hideApp();
      now = now.add(const Duration(minutes: 5));
      lock.showApp();
      expect(lock.isUnlocked, isFalse);
    });

    test('closes when somebody turned the clock back', () async {
      await lock.unlock(reason: 'why');
      lock.hideApp();
      now = now.subtract(const Duration(minutes: 1));
      lock.showApp();
      expect(lock.isUnlocked, isFalse);
    });
  });
}

class MemorySecureKeyValueStore implements SecureKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _Authenticator implements DeviceUnlockAuthenticator {
  const _Authenticator(this._answer);

  final UnlockResult Function() _answer;

  @override
  Future<UnlockResult> unlock({required String reason}) async => _answer();
}

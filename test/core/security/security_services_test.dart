import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/offline_authorisation.dart';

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
    test('unlocks with device authenticator and locks after timeout', () async {
      var now = DateTime.utc(2026, 8, 6, 8);
      final controller = AppLockController(
        authenticator: FakeAuthenticator(result: true),
        clock: () => now,
        lockAfter: const Duration(minutes: 5),
      );

      expect(await controller.unlock(), isTrue);
      expect(controller.canViewProtectedData, isTrue);

      now = now.add(const Duration(minutes: 6));
      controller.refreshLockState();

      expect(controller.state, AppLockState.locked);
      expect(controller.canViewProtectedData, isFalse);
    });

    test('guest mode never unlocks protected organisation data', () {
      final controller = AppLockController(
        authenticator: FakeAuthenticator(result: false),
      );

      controller.enterGuestOnlyMode();

      expect(controller.state, AppLockState.guestOnly);
      expect(controller.canUseGuestEmergencyMode, isTrue);
      expect(controller.canViewProtectedData, isFalse);
    });
  });

  group('offline authorisation', () {
    test(
      'moves from active to grace to expired without extending role grant',
      () {
        final issuedAt = DateTime.utc(2026, 8, 6, 8);
        final policy = OfflineAuthorisationPolicy(
          defaultGracePeriod: const Duration(hours: 24),
        );
        final snapshot = policy.issueSnapshot(
          snapshotId: 'snap_1',
          deviceId: 'dev_1',
          subjectId: 'subject_1',
          issuedAt: issuedAt,
          validity: const Duration(hours: 12),
          signatureKeyId: 'key_1',
          grants: [
            OrganisationRoleGrant(
              organisationId: 'org_1',
              role: 'responder',
              issuedAt: issuedAt,
              expiresAt: issuedAt.add(const Duration(hours: 12)),
            ),
          ],
        );

        expect(
          snapshot.statusAt(issuedAt.add(const Duration(hours: 1))),
          OfflineAuthorisationStatus.active,
        );
        expect(
          snapshot.statusAt(issuedAt.add(const Duration(hours: 13))),
          OfflineAuthorisationStatus.grace,
        );
        expect(
          snapshot.statusAt(issuedAt.add(const Duration(hours: 37))),
          OfflineAuthorisationStatus.expired,
        );
        expect(
          snapshot.allows(
            organisationId: 'org_1',
            role: 'responder',
            at: issuedAt.add(const Duration(hours: 13)),
          ),
          isFalse,
        );
      },
    );

    test('revoked grants block offline use immediately', () {
      final now = DateTime.utc(2026, 8, 6, 8);
      final snapshot = OfflineAuthorisationPolicy().issueSnapshot(
        snapshotId: 'snap_revoked',
        deviceId: 'dev_1',
        subjectId: 'subject_1',
        issuedAt: now,
        validity: const Duration(hours: 12),
        signatureKeyId: 'key_1',
        grants: [
          OrganisationRoleGrant(
            organisationId: 'org_1',
            role: 'responder',
            issuedAt: now,
            expiresAt: now.add(const Duration(hours: 12)),
            revokedAt: now.add(const Duration(minutes: 1)),
          ),
        ],
      );

      expect(
        snapshot.statusAt(now.add(const Duration(hours: 1))),
        OfflineAuthorisationStatus.revoked,
      );
      expect(
        snapshot.allows(
          organisationId: 'org_1',
          role: 'responder',
          at: now.add(const Duration(hours: 1)),
        ),
        isFalse,
      );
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

class FakeAuthenticator implements DeviceUnlockAuthenticator {
  FakeAuthenticator({required this.result});

  final bool result;

  @override
  Future<bool> unlock({required String reason}) async => result;
}

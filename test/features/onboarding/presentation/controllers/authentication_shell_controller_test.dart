import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/features/onboarding/presentation/controllers/authentication_shell_controller.dart';

void main() {
  test(
    'authentication shell prepares registration and exercise snapshot',
    () async {
      final store = MemoryDeviceIdentityRepository(
        DeviceIdentity(
          deviceId: 'dev_test',
          keyId: 'key_dev_test_ed25519',
          publicKey: 'public_key',
          publicKeyFingerprint: 'fingerprint',
          createdAt: DateTime.utc(2026, 8, 6),
        ),
      );
      final lock = AppLockController(
        authenticator: FakeAuthenticator(result: true),
        clock: () => DateTime.utc(2026, 8, 6, 8),
      );
      final controller = AuthenticationShellController(
        deviceIdentityRepository: store,
        appLockController: lock,
        authorisationPolicy: const OfflineAuthorisationPolicy(),
        clock: () => DateTime.utc(2026, 8, 6, 8),
      );

      await controller.load();
      await controller.createPendingRegistration('EXERCISE-2026');

      expect(controller.state.deviceIdentity?.deviceId, 'dev_test');
      expect(
        controller.state.registrationState,
        DeviceRegistrationState.pendingOnlineCheck,
      );

      await controller.unlockProtectedData();
      expect(controller.state.appLockState, AppLockState.unlocked);

      await controller.acceptExerciseSnapshot(
        organisationId: 'org_1',
        role: 'responder',
      );

      expect(
        controller.state.registrationState,
        DeviceRegistrationState.registered,
      );
      expect(controller.offlineStatus, OfflineAuthorisationStatus.active);
      expect(
        controller.state.authorisationSnapshot?.allows(
          organisationId: 'org_1',
          role: 'responder',
          at: DateTime.utc(2026, 8, 6, 9),
        ),
        isTrue,
      );
    },
  );

  test('short invitation code does not create pending registration', () async {
    final controller = AuthenticationShellController(
      deviceIdentityRepository: MemoryDeviceIdentityRepository(
        DeviceIdentity(
          deviceId: 'dev_test',
          keyId: 'key_dev_test_ed25519',
          publicKey: 'public_key',
          publicKeyFingerprint: 'fingerprint',
          createdAt: DateTime.utc(2026, 8, 6),
        ),
      ),
      appLockController: AppLockController(
        authenticator: FakeAuthenticator(result: false),
      ),
    );

    await controller.load();
    await controller.createPendingRegistration('123');

    expect(
      controller.state.registrationState,
      DeviceRegistrationState.unregistered,
    );
    expect(controller.state.lastMessage, AuthenticationMessage.codeTooShort);
  });
}

class MemoryDeviceIdentityRepository implements DeviceIdentityRepository {
  MemoryDeviceIdentityRepository(this.identity);

  DeviceIdentity identity;

  @override
  Future<DeviceIdentity> loadOrCreate() async => identity;

  @override
  Future<DeviceKeyMaterial?> readKeyMaterialForSigning() async {
    return DeviceKeyMaterial(identity: identity, signingSeedBase64Url: 'seed');
  }

  @override
  Future<void> rotateDeviceKey(DateTime now) async {
    identity = DeviceIdentity(
      deviceId: 'dev_rotated',
      keyId: 'key_dev_rotated_ed25519',
      publicKey: 'rotated_public_key',
      publicKeyFingerprint: 'rotated',
      createdAt: now,
    );
  }
}

class FakeAuthenticator implements DeviceUnlockAuthenticator {
  FakeAuthenticator({required this.result});

  final bool result;

  @override
  Future<bool> unlock({required String reason}) async => result;
}

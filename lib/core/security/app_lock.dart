import 'package:local_auth/local_auth.dart';

abstract interface class DeviceUnlockAuthenticator {
  Future<bool> unlock({required String reason});
}

class LocalAuthDeviceUnlockAuthenticator implements DeviceUnlockAuthenticator {
  LocalAuthDeviceUnlockAuthenticator({LocalAuthentication? localAuthentication})
    : _localAuthentication = localAuthentication ?? LocalAuthentication();

  final LocalAuthentication _localAuthentication;

  @override
  Future<bool> unlock({required String reason}) {
    return _localAuthentication.authenticate(
      localizedReason: reason,
      biometricOnly: false,
      persistAcrossBackgrounding: true,
      sensitiveTransaction: true,
    );
  }
}

enum AppLockState { locked, unlocked, guestOnly }

class AppLockController {
  AppLockController({
    required DeviceUnlockAuthenticator authenticator,
    DateTime Function()? clock,
    Duration lockAfter = const Duration(minutes: 5),
  }) : _authenticator = authenticator,
       _clock = clock ?? DateTime.now,
       _lockAfter = lockAfter;

  final DeviceUnlockAuthenticator _authenticator;
  final DateTime Function() _clock;
  final Duration _lockAfter;

  AppLockState _state = AppLockState.locked;
  DateTime? _lastUnlockedAt;

  AppLockState get state => _state;

  bool get canViewProtectedData => _state == AppLockState.unlocked;

  bool get canUseGuestEmergencyMode => _state != AppLockState.unlocked;

  void lock() {
    _state = AppLockState.locked;
    _lastUnlockedAt = null;
  }

  void enterGuestOnlyMode() {
    _state = AppLockState.guestOnly;
  }

  void refreshLockState() {
    final unlockedAt = _lastUnlockedAt;
    if (_state != AppLockState.unlocked || unlockedAt == null) return;

    if (_clock().toUtc().difference(unlockedAt) >= _lockAfter) {
      lock();
    }
  }

  Future<bool> unlock() async {
    final allowed = await _authenticator.unlock(
      reason: 'Unlock RescueMesh protected reports and organisation data.',
    );
    if (!allowed) return false;

    _state = AppLockState.unlocked;
    _lastUnlockedAt = _clock().toUtc();
    return true;
  }
}

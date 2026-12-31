import 'package:local_auth/local_auth.dart';

enum UnlockResult {
  unlocked,

  /// The person stopped it, or it was somebody else.
  refused,

  /// The phone has no code, pattern, or fingerprint that could be asked for.
  noScreenLock,
}

abstract interface class DeviceUnlockAuthenticator {
  /// [reason] is shown to the person by the phone.
  Future<UnlockResult> unlock({required String reason});
}

class LocalAuthDeviceUnlockAuthenticator implements DeviceUnlockAuthenticator {
  LocalAuthDeviceUnlockAuthenticator({LocalAuthentication? localAuthentication})
    : _localAuthentication = localAuthentication ?? LocalAuthentication();

  final LocalAuthentication _localAuthentication;

  @override
  Future<UnlockResult> unlock({required String reason}) async {
    try {
      final isRight = await _localAuthentication.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
        sensitiveTransaction: true,
      );
      return isRight ? UnlockResult.unlocked : UnlockResult.refused;
    } on LocalAuthException catch (error) {
      return error.code == LocalAuthExceptionCode.noCredentialsSet
          ? UnlockResult.noScreenLock
          : UnlockResult.refused;
    }
  }
}

/// Keeps the data of an organisation closed until the person proves that this is
/// their phone. An SOS and own reports never ask for it.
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

  bool _isUnlocked = false;

  /// Null while the app is on the screen.
  DateTime? _hiddenAt;

  bool get isUnlocked => _isUnlocked;

  void lock() => _isUnlocked = false;

  /// The person proved it in another way, such as with a password.
  void open() => _isUnlocked = true;

  void hideApp() => _hiddenAt ??= _clock();

  /// Locks when the app was away for too long. Also when the clock went back,
  /// because then nobody knows how long that was.
  void showApp() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt == null) return;
    final away = _clock().difference(hiddenAt);
    if (away.isNegative || away >= _lockAfter) lock();
  }

  Future<UnlockResult> unlock({required String reason}) async {
    final result = await _authenticator.unlock(reason: reason);
    _isUnlocked = result == UnlockResult.unlocked;
    return result;
  }
}

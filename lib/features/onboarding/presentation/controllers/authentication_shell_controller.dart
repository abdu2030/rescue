import 'package:flutter/foundation.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/device_identity.dart';
import '../../../../core/security/offline_authorisation.dart';

enum DeviceRegistrationState { unregistered, pendingOnlineCheck, registered }

/// What the last action did.
enum AuthenticationMessage {
  identityReady,
  unlocked,
  unlockFailed,
  guestOnly,
  codeTooShort,
  registrationSaved,
  snapshotSaved,
  locked,
}

class AuthenticationShellState {
  const AuthenticationShellState({
    this.deviceIdentity,
    this.registrationState = DeviceRegistrationState.unregistered,
    this.authorisationSnapshot,
    this.appLockState = AppLockState.locked,
    this.lastMessage,
    this.isLoading = false,
  });

  final DeviceIdentity? deviceIdentity;
  final DeviceRegistrationState registrationState;
  final OfflineAuthorisationSnapshot? authorisationSnapshot;
  final AppLockState appLockState;
  final AuthenticationMessage? lastMessage;
  final bool isLoading;

  AuthenticationShellState copyWith({
    DeviceIdentity? deviceIdentity,
    DeviceRegistrationState? registrationState,
    OfflineAuthorisationSnapshot? authorisationSnapshot,
    AppLockState? appLockState,
    AuthenticationMessage? lastMessage,
    bool? isLoading,
  }) {
    return AuthenticationShellState(
      deviceIdentity: deviceIdentity ?? this.deviceIdentity,
      registrationState: registrationState ?? this.registrationState,
      authorisationSnapshot:
          authorisationSnapshot ?? this.authorisationSnapshot,
      appLockState: appLockState ?? this.appLockState,
      lastMessage: lastMessage ?? this.lastMessage,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthenticationShellController extends ChangeNotifier {
  AuthenticationShellController({
    required DeviceIdentityRepository deviceIdentityRepository,
    required AppLockController appLockController,
    OfflineAuthorisationPolicy authorisationPolicy =
        const OfflineAuthorisationPolicy(),
    DateTime Function()? clock,
  }) : _deviceIdentityRepository = deviceIdentityRepository,
       _appLockController = appLockController,
       _authorisationPolicy = authorisationPolicy,
       _clock = clock ?? DateTime.now;

  final DeviceIdentityRepository _deviceIdentityRepository;
  final AppLockController _appLockController;
  final OfflineAuthorisationPolicy _authorisationPolicy;
  final DateTime Function() _clock;

  AuthenticationShellState _state = const AuthenticationShellState();

  AuthenticationShellState get state => _state;

  OfflineAuthorisationStatus get offlineStatus {
    final snapshot = _state.authorisationSnapshot;
    if (snapshot == null) return OfflineAuthorisationStatus.none;
    return snapshot.statusAt(_clock());
  }

  Future<void> load() async {
    _setState(_state.copyWith(isLoading: true));
    final identity = await _deviceIdentityRepository.loadOrCreate();
    _setState(
      _state.copyWith(
        deviceIdentity: identity,
        appLockState: _appLockController.state,
        isLoading: false,
        lastMessage: AuthenticationMessage.identityReady,
      ),
    );
  }

  Future<void> unlockProtectedData() async {
    final unlocked = await _appLockController.unlock();
    _setState(
      _state.copyWith(
        appLockState: _appLockController.state,
        lastMessage: unlocked
            ? AuthenticationMessage.unlocked
            : AuthenticationMessage.unlockFailed,
      ),
    );
  }

  void continueAsGuest() {
    _appLockController.enterGuestOnlyMode();
    _setState(
      _state.copyWith(
        appLockState: _appLockController.state,
        lastMessage: AuthenticationMessage.guestOnly,
      ),
    );
  }

  Future<void> createPendingRegistration(String invitationCode) async {
    final identity =
        _state.deviceIdentity ?? await _deviceIdentityRepository.loadOrCreate();
    final trimmedCode = invitationCode.trim();
    if (trimmedCode.length < 6) {
      _setState(
        _state.copyWith(
          deviceIdentity: identity,
          lastMessage: AuthenticationMessage.codeTooShort,
        ),
      );
      return;
    }

    _setState(
      _state.copyWith(
        deviceIdentity: identity,
        registrationState: DeviceRegistrationState.pendingOnlineCheck,
        lastMessage: AuthenticationMessage.registrationSaved,
      ),
    );
  }

  Future<void> acceptExerciseSnapshot({
    required String organisationId,
    required String role,
  }) async {
    final identity =
        _state.deviceIdentity ?? await _deviceIdentityRepository.loadOrCreate();
    final now = _clock().toUtc();
    final snapshot = _authorisationPolicy.issueSnapshot(
      snapshotId: 'snap_${identity.deviceId}_${now.millisecondsSinceEpoch}',
      deviceId: identity.deviceId,
      subjectId: 'subject_local_operator',
      issuedAt: now,
      validity: const Duration(hours: 12),
      grants: [
        OrganisationRoleGrant(
          organisationId: organisationId,
          role: role,
          issuedAt: now,
          expiresAt: now.add(const Duration(hours: 12)),
        ),
      ],
      signatureKeyId: identity.keyId,
    );

    _setState(
      _state.copyWith(
        deviceIdentity: identity,
        registrationState: DeviceRegistrationState.registered,
        authorisationSnapshot: snapshot,
        lastMessage: AuthenticationMessage.snapshotSaved,
      ),
    );
  }

  void lockNow() {
    _appLockController.lock();
    _setState(
      _state.copyWith(
        appLockState: _appLockController.state,
        lastMessage: AuthenticationMessage.locked,
      ),
    );
  }

  void _setState(AuthenticationShellState value) {
    _state = value;
    notifyListeners();
  }
}

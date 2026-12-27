import 'package:material_ui/material_ui.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/device_identity.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../controllers/authentication_shell_controller.dart';

class AuthenticationShellScreen extends StatefulWidget {
  const AuthenticationShellScreen({
    super.key,
    this.controller,
    this.showsExamples = false,
  });

  final AuthenticationShellController? controller;

  /// Offers an invented authorisation as a responder.
  final bool showsExamples;

  @override
  State<AuthenticationShellScreen> createState() =>
      _AuthenticationShellScreenState();
}

class _AuthenticationShellScreenState extends State<AuthenticationShellScreen> {
  late final AuthenticationShellController _controller;
  final _invitationController = TextEditingController(text: 'EXERCISE-2026');

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ??
        AuthenticationShellController(
          deviceIdentityRepository: SecureStorageDeviceIdentityRepository(
            store: FlutterSecureKeyValueStore(),
          ),
          appLockController: AppLockController(
            authenticator: LocalAuthDeviceUnlockAuthenticator(),
          ),
        );
    _controller.addListener(_onControllerChanged);
    _controller.load();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _invitationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    final identity = state.deviceIdentity;

    return RescueDetailPage(
      title: 'Authentication',
      children: [
        const InfoBand(
          icon: Icons.verified_user_outlined,
          title: 'Device registration shell',
          body:
              'Registration can be prepared offline, but organisation approval must be checked online before protected sync data is trusted.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        const SectionTitle('Device identity'),
        _StatusRow(
          icon: Icons.phone_android_outlined,
          title: identity?.deviceId ?? 'Preparing device identity',
          subtitle: identity == null
              ? 'Generating a local device key in secure storage.'
              : 'Key ${identity.keyId}',
          trailing: StateTag(
            icon: Icons.circle_outlined,
            label: _shortStatus(identity == null ? 'pending' : 'ready'),
            tone: identity == null ? RescueTone.warning : RescueTone.safe,
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('Local app lock'),
        _StatusRow(
          icon: Icons.lock_outline,
          title: _lockTitle(state.appLockState),
          subtitle:
              'Protected reports and organisation data require device unlock.',
          trailing: StateTag(
            icon: Icons.lock_outline,
            label: _shortStatus(state.appLockState.name),
            tone: state.appLockState == AppLockState.unlocked
                ? RescueTone.safe
                : RescueTone.warning,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: state.isLoading
                  ? null
                  : _controller.unlockProtectedData,
              icon: const Icon(Icons.fingerprint_outlined),
              label: const Text('Unlock'),
            ),
            OutlinedButton.icon(
              onPressed: state.isLoading ? null : _controller.lockNow,
              icon: const Icon(Icons.lock_outline),
              label: const Text('Lock'),
            ),
            OutlinedButton.icon(
              onPressed: state.isLoading ? null : _controller.continueAsGuest,
              icon: const Icon(Icons.emergency_outlined),
              label: const Text('Guest mode'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const SectionTitle('Organisation registration'),
        TextField(
          controller: _invitationController,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Invitation code',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: state.isLoading
                ? null
                : () => _controller.createPendingRegistration(
                    _invitationController.text,
                  ),
            icon: const Icon(Icons.cloud_sync_outlined),
            label: const Text('Prepare registration'),
          ),
        ),
        if (widget.showsExamples) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: state.isLoading
                  ? null
                  : () => _controller.acceptExerciseSnapshot(
                      organisationId: 'org_addis_field_exercise',
                      role: 'responder',
                    ),
              icon: const Icon(Icons.download_done_outlined),
              label: const Text('Load exercise snapshot'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const SectionTitle('Offline authorisation'),
        _StatusRow(
          icon: Icons.offline_bolt_outlined,
          title: _offlineTitle(_controller.offlineStatus),
          subtitle: _offlineSubtitle(state.authorisationSnapshot),
          trailing: StateTag(
            icon: Icons.offline_bolt_outlined,
            label: _shortStatus(_controller.offlineStatus.name),
            tone: _controller.offlineStatus == OfflineAuthorisationStatus.active
                ? RescueTone.safe
                : RescueTone.warning,
          ),
        ),
        if (state.lastMessage != null) ...[
          const SizedBox(height: 16),
          InfoBand(
            icon: Icons.info_outline,
            title: 'Status',
            body: state.lastMessage!,
            tone: RescueTone.info,
          ),
        ],
      ],
    );
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing,
    );
  }
}

String _lockTitle(AppLockState state) => switch (state) {
  AppLockState.locked => 'Locked',
  AppLockState.unlocked => 'Unlocked',
  AppLockState.guestOnly => 'Guest emergency mode',
};

String _offlineTitle(OfflineAuthorisationStatus status) => switch (status) {
  OfflineAuthorisationStatus.none => 'No offline authorisation snapshot',
  OfflineAuthorisationStatus.active => 'Authorised for offline use',
  OfflineAuthorisationStatus.grace => 'Grace period active',
  OfflineAuthorisationStatus.expired => 'Authorisation expired',
  OfflineAuthorisationStatus.revoked => 'Authorisation revoked',
};

String _offlineSubtitle(OfflineAuthorisationSnapshot? snapshot) {
  if (snapshot == null) {
    return 'Sign in online before protected sync.';
  }

  return 'Valid until ${snapshot.expiresAt.toLocal()} with grace until ${snapshot.graceEndsAt.toLocal()}.';
}

String _shortStatus(String value) {
  if (value.length <= 12) return value;
  return value.substring(0, 12);
}

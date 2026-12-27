import 'package:material_ui/material_ui.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/device_identity.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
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
    final texts = context.texts;
    final state = _controller.state;
    final identity = state.deviceIdentity;

    return RescueDetailPage(
      title: texts.accountTitle,
      children: [
        InfoBand(
          icon: RescueIcons.trusted,
          title: texts.accountShell,
          body: texts.accountShellNote,
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        SectionTitle(texts.accountDevice),
        _StatusRow(
          icon: RescueIcons.phone,
          title: identity?.deviceId ?? texts.accountDevicePreparing,
          subtitle: identity == null
              ? texts.accountDevicePreparingNote
              : texts.accountKey(identity.keyId),
          state: StateTag(
            icon: identity == null ? RescueIcons.time : RescueIcons.done,
            label: identity == null ? texts.accountPending : texts.accountReady,
            tone: identity == null ? RescueTone.warning : RescueTone.safe,
          ),
        ),
        const SizedBox(height: 16),
        SectionTitle(texts.accountLock),
        _StatusRow(
          icon: RescueIcons.lock,
          title: _lockTitle(texts, state.appLockState),
          subtitle: texts.accountLockNote,
          state: StateTag(
            icon: RescueIcons.lock,
            label: _lockLabel(texts, state.appLockState),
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
              icon: const Icon(RescueIcons.unlock),
              label: Text(texts.accountUnlock),
            ),
            OutlinedButton.icon(
              onPressed: state.isLoading ? null : _controller.lockNow,
              icon: const Icon(RescueIcons.lock),
              label: Text(texts.accountLockNow),
            ),
            OutlinedButton.icon(
              onPressed: state.isLoading ? null : _controller.continueAsGuest,
              icon: const Icon(RescueIcons.emergency),
              label: Text(texts.accountGuest),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionTitle(texts.accountRegistration),
        LabelledField(
          label: texts.accountCode,
          field: TextField(
            controller: _invitationController,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              prefixIcon: const Icon(RescueIcons.identity),
            ),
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
            icon: const Icon(RescueIcons.register),
            label: Text(texts.accountPrepare),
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
              icon: const Icon(RescueIcons.downloaded),
              label: Text(texts.accountExercise),
            ),
          ),
        ],
        const SizedBox(height: 16),
        SectionTitle(texts.accountOffline),
        _StatusRow(
          icon: RescueIcons.offlineAccess,
          title: _offlineTitle(texts, _controller.offlineStatus),
          subtitle: _offlineSubtitle(context, state.authorisationSnapshot),
          state: StateTag(
            icon: RescueIcons.offlineAccess,
            label: _offlineLabel(texts, _controller.offlineStatus),
            tone: _controller.offlineStatus == OfflineAuthorisationStatus.active
                ? RescueTone.safe
                : RescueTone.warning,
          ),
        ),
        if (state.lastMessage case final message?) ...[
          const SizedBox(height: 16),
          InfoBand(
            icon: RescueIcons.info,
            title: texts.accountStatus,
            body: _messageText(texts, message),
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
    required this.state,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget state;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.s,
        children: [Text(subtitle), state],
      ),
    );
  }
}

String _lockTitle(RescueLocalizations texts, AppLockState state) =>
    switch (state) {
      AppLockState.locked => texts.accountLocked,
      AppLockState.unlocked => texts.accountUnlocked,
      AppLockState.guestOnly => texts.accountGuestOnly,
    };

String _lockLabel(RescueLocalizations texts, AppLockState state) =>
    switch (state) {
      AppLockState.locked => texts.accountLocked,
      AppLockState.unlocked => texts.accountUnlocked,
      AppLockState.guestOnly => texts.accountGuestOnlyShort,
    };

String _offlineTitle(
  RescueLocalizations texts,
  OfflineAuthorisationStatus status,
) => switch (status) {
  OfflineAuthorisationStatus.none => texts.offlineNone,
  OfflineAuthorisationStatus.active => texts.offlineActive,
  OfflineAuthorisationStatus.grace => texts.offlineGrace,
  OfflineAuthorisationStatus.expired => texts.offlineExpired,
  OfflineAuthorisationStatus.revoked => texts.offlineRevoked,
};

String _offlineLabel(
  RescueLocalizations texts,
  OfflineAuthorisationStatus status,
) => switch (status) {
  OfflineAuthorisationStatus.none => texts.offlineNoneShort,
  OfflineAuthorisationStatus.active => texts.offlineActiveShort,
  OfflineAuthorisationStatus.grace => texts.offlineGraceShort,
  OfflineAuthorisationStatus.expired => texts.offlineExpiredShort,
  OfflineAuthorisationStatus.revoked => texts.offlineRevokedShort,
};

String _offlineSubtitle(
  BuildContext context,
  OfflineAuthorisationSnapshot? snapshot,
) {
  final texts = context.texts;
  if (snapshot == null) return texts.offlineSignIn;

  final formats = MaterialLocalizations.of(context);
  String text(DateTime time) => context.texts.timeOnDay(
    formats.formatMediumDate(time.toLocal()),
    formats.formatTimeOfDay(TimeOfDay.fromDateTime(time.toLocal())),
  );
  return texts.offlineValid(
    text(snapshot.expiresAt),
    text(snapshot.graceEndsAt),
  );
}

String _messageText(RescueLocalizations texts, AuthenticationMessage message) =>
    switch (message) {
      AuthenticationMessage.identityReady => texts.messageIdentity,
      AuthenticationMessage.unlocked => texts.messageUnlocked,
      AuthenticationMessage.unlockFailed => texts.messageUnlockFailed,
      AuthenticationMessage.guestOnly => texts.messageGuest,
      AuthenticationMessage.codeTooShort => texts.messageCode,
      AuthenticationMessage.registrationSaved => texts.messageRegistration,
      AuthenticationMessage.snapshotSaved => texts.messageSnapshot,
      AuthenticationMessage.locked => texts.messageLocked,
    };

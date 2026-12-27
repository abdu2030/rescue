import 'package:material_ui/material_ui.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/device_identity.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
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
        if (identity == null)
          SignRow(
            icon: RescueIcons.time,
            title: texts.accountDevicePreparing,
            details: [texts.accountDevicePreparingNote],
          )
        else
          SignRow(
            icon: RescueIcons.phone,
            tone: RescueTone.safe,
            title: texts.accountReady,
            details: [identity.deviceId, texts.accountKey(identity.keyId)],
          ),
        const SizedBox(height: 16),
        SectionTitle(texts.accountLock),
        SignRow(
          icon: RescueIcons.lock,
          title: _lockTitle(texts, state.appLockState),
          details: [texts.accountLockNote],
        ),
        const SizedBox(height: 12),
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
        SignRow(
          icon: RescueIcons.offlineAccess,
          tone: switch (_controller.offlineStatus) {
            OfflineAuthorisationStatus.none => RescueTone.info,
            OfflineAuthorisationStatus.active => RescueTone.safe,
            _ => RescueTone.warning,
          },
          title: _offlineTitle(texts, _controller.offlineStatus),
          details: [_offlineSubtitle(context, state.authorisationSnapshot)],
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

String _lockTitle(RescueLocalizations texts, AppLockState state) =>
    switch (state) {
      AppLockState.locked => texts.accountLocked,
      AppLockState.unlocked => texts.accountUnlocked,
      AppLockState.guestOnly => texts.accountGuestOnly,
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

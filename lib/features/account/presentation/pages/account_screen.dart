import 'package:material_ui/material_ui.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/account_keeper.dart';
import '../../domain/account_server.dart';
import '../account_texts.dart';
import '../controllers/account_controller.dart';
import '../widgets/password_dialog.dart';
import '../widgets/sign_in_form.dart';

/// For people who help an organisation. Nobody needs it for an SOS or a report.
class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.controller,
    this.onUpdates,
    this.onIncidents,
    this.hasWaiting = false,
  });

  final AccountController controller;

  /// Opens what waits for the organisations, and what came from them.
  final VoidCallback? onUpdates;

  /// Opens the emergencies on which members work together.
  final VoidCallback? onIncidents;

  /// Something that the person told an organisation is not confirmed.
  final bool hasWaiting;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  AccountController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    if (!_controller.isLocked) _controller.loadPhones();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => RescueDetailPage(
      title: context.texts.menuAccess,
      children: _controller.isLoading ? const [] : _parts(context),
    ),
  );

  List<Widget> _parts(BuildContext context) {
    final account = _controller.account;
    return [
      if (_controller.problem case final problem?) ...[
        ProblemBand(problem),
        const SizedBox(height: RescueSpace.l),
      ],
      if (account == null)
        ..._signedOut(context)
      else if (_controller.isLocked)
        ..._locked(context)
      else
        ..._open(context, account),
    ];
  }

  List<Widget> _signedOut(BuildContext context) {
    final texts = context.texts;
    return [
      if (_controller.wasBlocked)
        InfoBand(
          icon: RescueIcons.refused,
          tone: RescueTone.warning,
          title: texts.accountBlockedTitle,
          body: texts.accountBlockedNote,
        )
      else if (_controller.isSignedOutAlone)
        InfoBand(
          icon: RescueIcons.syncProblem,
          tone: RescueTone.warning,
          title: texts.accountSignedOutAlone,
          body: texts.accountSignedOutAloneNote,
          isLive: true,
        )
      else
        InfoBand(
          icon: RescueIcons.info,
          tone: RescueTone.info,
          title: texts.accountGuest,
          body: texts.accountGuestNote,
        ),
      const SizedBox(height: RescueSpace.l),
      SignInForm(controller: _controller),
    ];
  }

  List<Widget> _locked(BuildContext context) {
    final texts = context.texts;
    return [
      InfoBand(
        icon: RescueIcons.lock,
        tone: RescueTone.info,
        title: switch (_controller.lockProblem) {
          UnlockResult.noScreenLock => texts.accountNoScreenLock,
          UnlockResult.refused => texts.accountNotUnlocked,
          _ => texts.accountLocked,
        },
        body: switch (_controller.lockProblem) {
          UnlockResult.noScreenLock => texts.accountNoScreenLockNote,
          _ => texts.accountLockedNote,
        },
        isLive: _controller.lockProblem != null,
      ),
      const SizedBox(height: RescueSpace.l),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () =>
              _controller.unlock(reason: texts.accountUnlockReason),
          icon: const Icon(RescueIcons.unlock),
          label: Text(texts.accountUnlock),
        ),
      ),
      const SizedBox(height: RescueSpace.s),
      _signOutButton(context),
    ];
  }

  List<Widget> _open(BuildContext context, PhoneAccount account) {
    final texts = context.texts;
    return [
      if (_controller.blocked case final phone?) ...[
        InfoBand(
          icon: RescueIcons.done,
          tone: RescueTone.safe,
          title: texts.accountPhoneIsBlocked(phone.label),
          body: texts.accountPhoneIsBlockedNote,
          isLive: true,
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      SignRows(
        children: [
          SignRow(
            icon: RescueIcons.identity,
            title: account.email,
            details: [texts.accountSignedIn],
          ),
          _offline(context, account),
        ],
      ),
      if (account.hasEnded) ...[
        const SizedBox(height: RescueSpace.l),
        SignInForm(controller: _controller, account: account),
      ],
      const SizedBox(height: RescueSpace.l),
      SectionTitle(texts.accountOrganisations),
      SignRows(
        children: [
          for (final grant in account.authorisation.snapshot.grants)
            SignRow(
              icon: RescueIcons.people,
              title: grant.organisationName,
              details: [roleText(texts, grant.role)],
            ),
          if (account.authorisation.snapshot.grants.isEmpty)
            SignRow(
              icon: RescueIcons.people,
              title: texts.accountNoOrganisation,
              details: [texts.accountNoOrganisationNote],
            ),
          if (widget.onIncidents case final onIncidents?)
            SignRow(
              icon: RescueIcons.emergency,
              title: texts.incidentsTitle,
              details: [texts.incidentsNote],
              onTap: onIncidents,
            ),
          if (widget.onUpdates case final onUpdates?)
            SignRow(
              icon: RescueIcons.register,
              title: texts.syncTitle,
              details: [texts.syncTitleNote],
              onTap: onUpdates,
            ),
        ],
      ),
      if (!account.hasEnded) ...[
        const SizedBox(height: RescueSpace.l),
        SectionTitle(texts.accountPhones),
        ..._phones(context),
      ],
      const SizedBox(height: RescueSpace.l),
      _signOutButton(context),
    ];
  }

  Widget _offline(BuildContext context, PhoneAccount account) {
    final texts = context.texts;
    final until = clockText(
      context,
      account.authorisation.endsAt,
      _controller.now,
    );
    return switch (_controller.status) {
      OfflineAuthorisationStatus.active => SignRow(
        icon: RescueIcons.offlineAccess,
        tone: RescueTone.safe,
        title: texts.offlineActive,
        details: [texts.offlineActiveNote(until)],
      ),
      OfflineAuthorisationStatus.grace => SignRow(
        icon: RescueIcons.offlineAccess,
        tone: RescueTone.warning,
        title: texts.offlineGrace,
        details: [texts.offlineGraceNote(until)],
      ),
      OfflineAuthorisationStatus.expired => SignRow(
        icon: RescueIcons.expired,
        tone: RescueTone.warning,
        title: texts.offlineExpired,
        details: [texts.offlineExpiredNote],
      ),
      _ => const SizedBox.shrink(),
    };
  }

  List<Widget> _phones(BuildContext context) {
    final texts = context.texts;
    final phones = _controller.phones;
    return [
      if (_controller.phonesProblem case final problem?)
        ProblemBand(problem, title: texts.accountPhonesMissing),
      if (phones == null && _controller.phonesProblem == null)
        Text(texts.accountPhonesLoading),
      if (phones != null && phones.isNotEmpty)
        SignRows(
          children: [for (final phone in phones) _phone(context, phone)],
        ),
    ];
  }

  Widget _phone(BuildContext context, RegisteredPhone phone) {
    final texts = context.texts;
    final mayBlock = !phone.isThisPhone && phone.state != PhoneState.revoked;
    return SignRow(
      icon: RescueIcons.phone,
      title: phone.label,
      state: switch (phone.state) {
        _ when phone.isThisPhone => SignState(
          texts.accountThisPhone,
          icon: RescueIcons.done,
          tone: RescueTone.safe,
        ),
        PhoneState.active => null,
        PhoneState.signedOut => SignState(
          texts.accountPhoneSignedOut,
          icon: RescueIcons.info,
          tone: RescueTone.info,
        ),
        PhoneState.revoked => SignState(
          texts.accountPhoneBlocked,
          icon: RescueIcons.refused,
          tone: RescueTone.warning,
        ),
      },
      note: texts.accountSeen(timeText(context, phone.seenAt, _controller.now)),
      action: mayBlock
          ? OutlinedButton.icon(
              onPressed: _controller.isBusy ? null : () => _block(phone),
              icon: const Icon(RescueIcons.refused),
              label: Text(texts.accountBlock(phone.label)),
            )
          : null,
    );
  }

  Widget _signOutButton(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: _controller.isBusy ? null : _signOut,
      child: Text(context.texts.accountSignOut),
    ),
  );

  Future<void> _block(RegisteredPhone phone) async {
    final texts = context.texts;
    final reason = await askToChoose<BlockReason>(
      context,
      title: texts.accountBlockAsk(phone.label),
      note: texts.accountBlockNote,
      choices: {
        BlockReason.lost: texts.accountBlockLost,
        BlockReason.stolen: texts.accountBlockStolen,
        BlockReason.replaced: texts.accountBlockReplaced,
      },
      keepLabel: texts.accountBlockNot,
    );
    if (reason == null || await _controller.block(phone, reason)) return;
    if (!mounted) return;
    final password = await askForPassword(context);
    if (password == null) return;
    await _controller.block(phone, reason, password: password);
  }

  Future<void> _signOut() async {
    final texts = context.texts;
    final isSure = await askToChoose<bool>(
      context,
      title: texts.accountSignOutAsk,
      note: [
        texts.accountSignOutNote,
        if (widget.hasWaiting) texts.accountSignOutWaiting,
      ].join(' '),
      choices: {true: texts.accountSignOut},
      keepLabel: texts.accountStay,
    );
    if (isSure ?? false) await _controller.signOut();
  }
}

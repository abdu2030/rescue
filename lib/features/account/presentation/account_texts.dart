import 'package:material_ui/material_ui.dart';

import '../../../core/security/offline_authorisation.dart';
import '../../../design_system/components/info_band.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/texts.dart';
import '../domain/account_server.dart';

String roleText(RescueLocalizations texts, OrganisationRole role) =>
    switch (role) {
      OrganisationRole.volunteer => texts.roleVolunteer,
      OrganisationRole.responder => texts.roleResponder,
      OrganisationRole.coordinator => texts.roleCoordinator,
      OrganisationRole.administrator => texts.roleAdministrator,
    };

/// What went wrong, and what the person can do about it.
class ProblemBand extends StatelessWidget {
  const ProblemBand(this.problem, {super.key, this.title});

  final AccountException problem;

  /// Replaces the usual one.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final (title, body) = _words(context.texts);
    return InfoBand(
      icon: RescueIcons.problem,
      tone: RescueTone.warning,
      title: this.title ?? title,
      body: body,
      isLive: true,
    );
  }

  (String, String) _words(RescueLocalizations texts) => switch (problem) {
    AccountException(hasAccount: true) => (
      texts.accountReady,
      texts.accountReadyNote,
    ),
    AccountException(problem: final problem, :final comeAgainAfter) =>
      switch (problem) {
        AccountProblem.noAnswer => (
          texts.accountNoAnswer,
          texts.accountNoAnswerNote,
        ),
        AccountProblem.notBelieved => (
          texts.accountNotBelieved,
          texts.accountNotBelievedNote,
        ),
        AccountProblem.signInNeeded => (
          texts.accountSignInNeeded,
          texts.accountSignInNeededNote,
        ),
        AccountProblem.wrongCredentials => (
          texts.accountWrong,
          texts.accountWrongNote,
        ),
        AccountProblem.wrongInvitation => (
          texts.accountWrongCode,
          texts.accountWrongCodeNote,
        ),
        AccountProblem.weakPassword => (
          texts.accountWeakPassword,
          texts.accountWeakPasswordNote,
        ),
        AccountProblem.deviceRevoked => (
          texts.accountBlockedTitle,
          texts.accountBlockedNote,
        ),
        AccountProblem.tooManyDevices => (
          texts.accountTooMany,
          texts.accountTooManyNote,
        ),
        AccountProblem.busy => (
          texts.accountBusy,
          texts.accountBusyNote(
            ((comeAgainAfter?.inSeconds ?? 60) / 60).ceil(),
          ),
        ),
        AccountProblem.refused ||
        AccountProblem.otherAccount ||
        AccountProblem.passwordNeeded => (
          texts.accountRefused,
          texts.accountRefusedNote,
        ),
      },
  };
}

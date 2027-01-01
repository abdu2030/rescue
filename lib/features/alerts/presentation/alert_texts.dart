import 'package:material_ui/material_ui.dart';

import '../../../design_system/components/sign_row.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/texts.dart';
import '../../../l10n/time_text.dart';
import '../domain/public_alert.dart';

/// Who it is from, and if that was checked.
String alertMark(RescueLocalizations texts, PublicAlert alert) =>
    alert.isExample
    ? texts.alertExample
    : alert.isPractice
    ? texts.alertPractice
    : [
        // Anybody can claim to be an authority.
        alert.source == AlertSource.authority && !alert.isSignatureChecked
            ? texts.alertClaimed
            : texts.alertSource(alert.source.name),
        alert.isSignatureChecked ? texts.alertSigned : texts.alertUnsigned,
      ].join(' ');

/// Yellow is only for an alert that is proven to be official.
RescueTone alertTone(PublicAlert alert, DateTime now) =>
    alert.isExample || alert.isPractice
    ? RescueTone.exercise
    : alert.isProvenOfficial && alert.isActiveAt(now)
    ? RescueTone.warning
    : RescueTone.info;

/// The colour of what happened, but only for an alert that is proven to be
/// official. Every other one stays quiet.
RescueTone alertSignTone(PublicAlert alert, DateTime now) =>
    switch (alertTone(alert, now)) {
      RescueTone.warning => RescueTone.forIncident(alert.kind.name),
      final tone => tone,
    };

/// [alertMark] for a list. Green is only for a proof.
SignState alertState(RescueLocalizations texts, PublicAlert alert) {
  final (icon, tone) = alert.isExample || alert.isPractice
      ? (RescueIcons.practice, RescueTone.exercise)
      : alert.isProvenOfficial
      ? (RescueIcons.verified, RescueTone.safe)
      : (RescueIcons.unknown, RescueTone.info);
  return SignState(alertMark(texts, alert), icon: icon, tone: tone);
}

/// Where and until when, or since when it is over.
String alertTimeText(BuildContext context, PublicAlert alert, DateTime now) {
  final texts = context.texts;
  if (alert.replacedAt case final replacedAt?) {
    return texts.alertReplaced(timeText(context, replacedAt, now));
  }
  return alert.isActiveAt(now)
      ? texts.alertWhere(alert.area, clockText(context, alert.endsAt, now))
      : texts.alertEnded(timeText(context, alert.endsAt, now));
}

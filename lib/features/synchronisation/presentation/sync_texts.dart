import 'package:material_ui/material_ui.dart';

import '../../../design_system/components/sign_row.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/texts.dart';
import '../../../l10n/time_text.dart';
import '../domain/organisation_sync.dart';
import '../domain/sync_push.dart';
import '../domain/sync_stock.dart';

/// What happened, then what the phone does next and what the person can do.
/// [again] is when the phone tries again.
(String, String) syncProblemWords(
  RescueLocalizations texts,
  SyncProblem problem, {
  required String again,
}) => switch (problem) {
  SyncProblem.noInternet => (texts.syncNoInternet, texts.syncNoInternetNote),
  SyncProblem.noAnswer => (texts.syncSilent, texts.syncSilentNote(again)),
  SyncProblem.notBelieved => (
    texts.syncNotBelieved,
    texts.syncNotBelievedNote(again),
  ),
  SyncProblem.refused => (texts.syncRefused, texts.syncRefusedNote(again)),
  SyncProblem.signInNeeded => (texts.syncSignIn, texts.syncSignInNote),
  SyncProblem.busy => (texts.syncCrowded, texts.syncCrowdedNote(again)),
  SyncProblem.storage => (texts.syncStorage, texts.syncStorageNote),
};

/// What became of [command], in the same order.
({SignState state, String note}) commandWords(
  BuildContext context,
  ToldCommand command,
  DateTime now,
) {
  final texts = context.texts;
  final (title, note, icon, tone) = switch (command.state) {
    CommandState.received => (
      texts.commandReceived,
      texts.commandReceivedNote(clockText(context, command.receivedAt!, now)),
      RescueIcons.done,
      RescueTone.safe,
    ),
    CommandState.queued when command.isTooOld(now) => (
      texts.commandTooOld,
      texts.commandTooOldNote,
      RescueIcons.expired,
      RescueTone.warning,
    ),
    CommandState.queued when command.refusal != null => (
      texts.commandNotKnown,
      texts.commandNotKnownNote,
      RescueIcons.time,
      RescueTone.info,
    ),
    CommandState.queued when command.hasLeft => (
      texts.commandOpen,
      texts.commandOpenNote,
      RescueIcons.time,
      RescueTone.info,
    ),
    CommandState.queued => (
      texts.commandOnlyHere,
      texts.commandOnlyHereNote,
      RescueIcons.savedHere,
      RescueTone.info,
    ),
    CommandState.refused => switch (command.refusal) {
      CommandRefusal.notAllowed => (
        texts.commandNotAllowed,
        texts.commandNotAllowedNote,
        RescueIcons.refused,
        RescueTone.warning,
      ),
      CommandRefusal.tooOld => (
        texts.commandTooOld,
        texts.commandTooOldNote,
        RescueIcons.expired,
        RescueTone.warning,
      ),
      _ => (
        texts.commandNotValid,
        texts.commandNotValidNote,
        RescueIcons.problem,
        RescueTone.warning,
      ),
    },
  };
  return (state: SignState(title, icon: icon, tone: tone), note: note);
}

/// Whether [a] came less far than [b], so that the person should know it first.
bool isBehind(ToldCommand a, ToldCommand b, DateTime now) =>
    _distance(a, now) < _distance(b, now);

int _distance(ToldCommand command, DateTime now) => switch (command.state) {
  CommandState.refused => 0,
  CommandState.queued when command.isTooOld(now) => 0,
  CommandState.queued => command.hasLeft ? 2 : 1,
  CommandState.received => 3,
};

/// Null for [command] when the person never said it.
String availabilityText(
  BuildContext context,
  ToldCommand? command,
  DateTime now,
) {
  final texts = context.texts;
  final minutes = command?.payload['availableMinutes'];
  if (command == null || minutes is! int) return texts.availabilityUnknown;
  if (minutes == 0) return texts.availabilityNo;
  final until = command.writtenAt.add(Duration(minutes: minutes));
  return until.isAfter(now)
      ? texts.availabilityUntil(clockText(context, until, now))
      : texts.availabilityOver;
}

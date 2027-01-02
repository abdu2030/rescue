import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../core/position/position.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/position_text.dart';
import '../../../../l10n/texts.dart';
import '../../domain/position_choice.dart';
import '../../domain/position_finder.dart';

/// What the phone knows about its position, and what the person can do when it is
/// nothing.
class PositionState extends StatelessWidget {
  const PositionState(
    this.search, {
    super.key,
    required this.openSettings,
    this.told,
    this.title,
    this.canRepeat = true,
  });

  final PositionSearch search;
  final Future<bool> Function(SettingsPage page) openSettings;

  /// What others can read already. It is shown instead of a newer one.
  final Position? told;

  /// Above a position. Null for the usual words.
  final String? title;

  /// Shows a button for measuring once more.
  final bool canRepeat;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final position = told ?? search.position;
    final problem = search.problem;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (position != null)
            SignRow(
              icon: position.isMeasured ? RescueIcons.here : RescueIcons.pin,
              tone: RescueTone.safe,
              title: title ?? positionTitle(texts, position),
              details: [
                positionText(context, position, search.now),
                if (search.isRunning) texts.positionBetter,
              ],
              action: search.isRunning || !position.isMeasured || !canRepeat
                  ? null
                  : _button(texts.positionAgain, _measure),
            )
          else if (search.isRunning)
            SignRow(
              icon: RescueIcons.here,
              title: texts.positionSearching,
              details: [texts.positionSearchingNote],
            ),
          if (problem != null) _problem(texts, problem),
          if (search.isOnlyRough && search.choice == PositionChoice.exact)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: RescueSpace.s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: RescueSpace.s,
                children: [
                  Text(texts.positionOnlyRough),
                  _button(texts.openPermissions, () => _open(SettingsPage.app)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _problem(RescueLocalizations texts, PositionProblem problem) {
    final (title, note, action) = switch (problem) {
      PositionProblem.needsPermission => (
        texts.positionNotAllowed,
        texts.positionNotAllowedNote,
        _button(texts.positionAllow, _measure),
      ),
      PositionProblem.blocked => (
        texts.positionBlocked,
        texts.positionBlockedNote,
        _button(texts.openPermissions, () => _open(SettingsPage.app)),
      ),
      PositionProblem.off => (
        texts.positionOff,
        texts.positionOffNote,
        _button(texts.positionOpenSettings, () => _open(SettingsPage.position)),
      ),
      PositionProblem.missing => (
        texts.positionMissing,
        texts.positionMissingNote,
        null,
      ),
      PositionProblem.notFound => (
        texts.positionNotFound,
        texts.positionNotFoundNote,
        _button(texts.positionAgain, _measure),
      ),
    };
    return SignRow(
      icon: RescueIcons.noPosition,
      tone: RescueTone.warning,
      title: title,
      details: [note],
      action: action,
    );
  }

  Widget _button(String label, VoidCallback onPressed) =>
      OutlinedButton(onPressed: onPressed, child: Text(label));

  void _measure() => unawaited(
    search.measure(
      search.choice == PositionChoice.roughly
          ? PositionChoice.roughly
          : PositionChoice.exact,
    ),
  );

  void _open(SettingsPage page) => unawaited(openSettings(page));
}

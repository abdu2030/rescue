import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_type.dart';
import 'side_by_side.dart';
import 'status_line.dart';

/// Red from edge to edge for as long as an SOS is active.
class SosBand extends StatelessWidget {
  const SosBand({
    super.key,
    required this.title,
    this.note,
    this.mark,
    this.isActive = true,
    this.actions = const [],
    this.onTap,
  });

  final String title;
  final String? note;

  /// A few words above the title, such as "Practice version".
  final String? mark;

  /// Without an active SOS, and on a screen that must stay dark, it is as dark as
  /// the bar at the top.
  final bool isActive;

  /// Buttons next to each other, or with large text below each other.
  final List<SosBandAction> actions;

  /// An arrow shows that the band can be pressed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: isActive ? RescueColors.red : StatusLine.groundOf(context),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: RescueSpace.edge,
          vertical: RescueSpace.m,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.s,
          children: [
            Row(
              children: [
                Expanded(child: _words(context)),
                if (onTap != null)
                  const Icon(RescueIcons.next, color: RescueColors.paper),
              ],
            ),
            if (actions.isNotEmpty) _buttons(),
          ],
        ),
      ),
    ),
  );

  /// The seconds in the note change all the time. A screen reader must not say
  /// everything again each time, so the note is not part of the live title.
  /// A band that can be pressed is one button with all its words.
  Widget _words(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isButton = onTap != null;
    return DefaultTextStyle.merge(
      style: const TextStyle(color: RescueColors.paper),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: !isButton,
            liveRegion: true,
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mark case final mark?)
                  Text(
                    mark,
                    style: text.bodySmall?.copyWith(color: RescueColors.paper),
                  ),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: RescueType.maxScaleOfLargeText,
                  child: Text(
                    title,
                    style: text.headlineSmall?.copyWith(
                      color: RescueColors.paper,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (note case final note?)
            Semantics(container: !isButton, child: Text(note)),
        ],
      ),
    );
  }

  Widget _buttons() => SideBySide(
    words: [for (final action in actions) action.label],
    children: [
      for (final action in actions)
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: RescueColors.paper,
            disabledForegroundColor: RescueColors.paper,
            minimumSize: const Size(48, 48),
            side: const BorderSide(
              color: RescueColors.paper,
              width: RescueRule.frame,
            ),
          ),
          onPressed: action.onPressed,
          child: Text(action.label),
        ),
    ],
  );
}

class SosBandAction {
  const SosBandAction(this.label, this.onPressed);

  final String label;
  final VoidCallback? onPressed;
}

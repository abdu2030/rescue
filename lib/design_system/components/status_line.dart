import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';

/// One dark line at the top that says how things are. A yellow sign shows a
/// problem, so nothing else may use one here.
class StatusLine extends StatelessWidget {
  const StatusLine(
    this.text, {
    super.key,
    required this.hint,
    required this.onTap,
    this.isProblem = false,
    this.actions = const [],
  });

  final String text;

  /// What a tap does, for people who cannot see the screen.
  final String hint;
  final VoidCallback onTap;
  final bool isProblem;
  final List<Widget> actions;

  /// Also the ground behind the clock of the phone.
  static Color groundOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? RescueColors.nightField
      : RescueColors.ink;

  @override
  Widget build(BuildContext context) => Material(
    color: groundOf(context),
    child: IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: RescueColors.paper),
      ),
      child: Row(
        children: [
          Expanded(child: _line(context)),
          ...actions,
        ],
      ),
    ),
  );

  Widget _line(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    button: true,
    onTapHint: hint,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(
          horizontal: RescueSpace.edge,
          vertical: RescueSpace.s,
        ),
        child: Row(
          spacing: RescueSpace.m,
          children: [
            if (isProblem)
              const Icon(RescueIcons.warning, color: RescueColors.yellow),
            Expanded(
              child: Text(
                text,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: RescueColors.paper),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

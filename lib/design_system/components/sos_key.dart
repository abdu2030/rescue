import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_type.dart';

/// The red key in the bottom corner. It is in the same place on every screen.
class SosKey extends StatelessWidget {
  const SosKey(this.label, {super.key, required this.onPressed});

  static const width = 80.0;

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _Pressable(
    onPressed: onPressed,
    child: Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: RescueSpace.s),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(color: RescueColors.paper),
        ),
      ),
    ),
  );
}

/// The large field that the key grows into.
class SosField extends StatelessWidget {
  const SosField({
    super.key,
    required this.label,
    required this.action,
    required this.note,
    required this.onPressed,
  });

  final String label;

  /// What a press does.
  final String action;
  final String note;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _Pressable(
      onPressed: onPressed,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 128),
        padding: const EdgeInsets.symmetric(
          horizontal: RescueSpace.edge,
          vertical: RescueSpace.m,
        ),
        child: Row(
          spacing: RescueSpace.edge,
          children: [
            Text(
              label,
              // A sign more than a word. It cannot be missed at any size.
              textScaler: TextScaler.noScaling,
              style: text.displayLarge?.copyWith(color: RescueColors.paper),
            ),
            Expanded(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: RescueType.maxScaleOfLargeText,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: RescueSpace.xs,
                  children: [
                    Text(
                      action,
                      style: text.titleLarge?.copyWith(
                        color: RescueColors.paper,
                      ),
                    ),
                    Text(
                      note,
                      style: const TextStyle(color: RescueColors.paper),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pressable extends StatelessWidget {
  const _Pressable({required this.onPressed, required this.child});

  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: Material(
        color: RescueColors.red,
        child: InkWell(
          onTap: onPressed,
          child: SafeArea(top: false, left: false, child: child),
        ),
      ),
    ),
  );
}

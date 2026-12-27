import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'sos_key.dart';

/// The buttons of a task, with the SOS key in its corner.
class ActionBar extends StatelessWidget {
  const ActionBar({
    super.key,
    required this.child,
    required this.sosLabel,
    required this.onSos,
  });

  final Widget child;
  final String sosLabel;
  final VoidCallback onSos;

  @override
  Widget build(BuildContext context) => CornerKeyBar(
    sosLabel: sosLabel,
    onSos: onSos,
    child: SafeArea(
      top: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.all(RescueSpace.m),
        child: child,
      ),
    ),
  );
}

/// A bar at the bottom below a thick line. The SOS key fills the corner from
/// edge to edge, so that it cannot be missed.
class CornerKeyBar extends StatelessWidget {
  const CornerKeyBar({
    super.key,
    required this.child,
    required this.sosLabel,
    required this.onSos,
  });

  final Widget child;
  final String sosLabel;

  /// Null where the large field is on the screen already.
  final VoidCallback? onSos;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        top: BorderSide(
          color: Theme.of(context).colorScheme.outline,
          width: RescueRule.part,
        ),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.only(top: RescueRule.part),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child),
            if (onSos case final onSos?) SosKey(sosLabel, onPressed: onSos),
          ],
        ),
      ),
    ),
  );
}

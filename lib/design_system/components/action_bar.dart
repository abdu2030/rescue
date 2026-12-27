import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'key_side.dart';
import 'sos_key.dart';

/// The buttons of a task, with the SOS key in its corner.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.child, required this.sosKey});

  final Widget child;

  /// A [SosKey]. The app decides what it does.
  final Widget sosKey;

  @override
  Widget build(BuildContext context) {
    final isKeyLeft = KeySide.isLeftOf(context);
    return CornerKeyBar(
      sosKey: sosKey,
      child: SafeArea(
        top: false,
        left: !isKeyLeft,
        right: isKeyLeft,
        child: Padding(
          padding: const EdgeInsets.all(RescueSpace.m),
          child: child,
        ),
      ),
    );
  }
}

/// A bar at the bottom below a thick line. The SOS key fills the corner from
/// edge to edge, so that it cannot be missed.
class CornerKeyBar extends StatelessWidget {
  const CornerKeyBar({super.key, required this.child, required this.sosKey});

  final Widget child;

  /// Null where the large field is on the screen already.
  final Widget? sosKey;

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
          children: KeySide.isLeftOf(context)
              ? [?sosKey, Expanded(child: child)]
              : [Expanded(child: child), ?sosKey],
        ),
      ),
    ),
  );
}

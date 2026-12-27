import 'package:material_ui/material_ui.dart';

/// Tells the bars at the bottom in which corner the SOS key is. The right one,
/// unless the person uses the left hand.
class KeySide extends InheritedWidget {
  const KeySide({super.key, required this.isLeft, required super.child});

  final bool isLeft;

  static bool isLeftOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KeySide>()?.isLeft ?? false;

  @override
  bool updateShouldNotify(KeySide old) => isLeft != old.isLeft;
}

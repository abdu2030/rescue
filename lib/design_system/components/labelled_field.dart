import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';

/// A field with its name above it. The name in the frame, which the field could
/// draw itself, is too small and cuts off high letters such as Ethiopic ones.
class LabelledField extends StatelessWidget {
  const LabelledField({super.key, required this.label, required this.field});

  final String label;
  final Widget field;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: RescueSpace.xs,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        field,
      ],
    ),
  );
}

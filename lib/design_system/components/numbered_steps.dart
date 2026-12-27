import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';

/// What to do, in this order.
class NumberedSteps extends StatelessWidget {
  const NumberedSteps(this.steps, {super.key});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      spacing: RescueSpace.m,
      children: [
        for (final (index, step) in steps.indexed)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: RescueSpace.edge,
              children: [
                // The digits are not equally wide.
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(16),
                  child: Text('${index + 1}', style: text.headlineSmall),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(step, style: text.titleMedium),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

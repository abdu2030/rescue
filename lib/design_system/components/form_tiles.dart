import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';

class ReviewRow extends StatelessWidget {
  const ReviewRow(this.label, this.value, this.icon, {super.key});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: RescueSpace.m),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          Icon(icon),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                Text(value),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CheckItem extends StatelessWidget {
  const CheckItem(this.label, this.checked, {super.key});

  final String label;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: checked,
      onChanged: (_) {},
      title: Text(label),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}

import 'package:material_ui/material_ui.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 8),
              child: FilterChip(
                selected: i == 0,
                label: Text(labels[i]),
                onSelected: (_) {},
              ),
            ),
        ],
      ),
    );
  }
}

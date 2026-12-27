import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import 'page_scaffold.dart';

/// Asks before something that cannot be undone. Returns null when the person
/// chose [keepLabel] or left the question.
Future<T?> askToChoose<T>(
  BuildContext context, {
  required String title,
  required String note,
  required Map<T, String> choices,
  required String keepLabel,
}) => showDialog<T>(
  context: context,
  builder: (context) => SimpleDialog(
    title: Text(title),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          RescueSpace.l,
          0,
          RescueSpace.l,
          RescueSpace.s,
        ),
        child: Text(note),
      ),
      for (final MapEntry(key: choice, value: label) in choices.entries)
        _Option(label, onPressed: () => Navigator.pop(context, choice)),
      _Option(keepLabel, onPressed: () => Navigator.pop(context)),
    ],
  ),
);

class _Option extends StatelessWidget {
  const _Option(this.label, {required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MovingInk(
    child: SimpleDialogOption(
      onPressed: onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: AlignmentDirectional.centerStart,
        child: Text(label, style: Theme.of(context).textTheme.titleMedium),
      ),
    ),
  );
}

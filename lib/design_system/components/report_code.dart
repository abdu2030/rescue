import 'package:material_ui/material_ui.dart';

/// The short code that people can read to each other to find a report.
class ReportCode extends StatelessWidget {
  const ReportCode(
    this.code, {
    super.key,
    required this.label,
    required this.hint,
  });

  final String code;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.titleMedium),
        // Read out letter by letter instead of as a word. One line, because a
        // code in two parts is easy to misread.
        FittedBox(
          child: Text(
            code,
            semanticsLabel: code.replaceAll('-', '').split('').join(' '),
            style: text.displaySmall?.copyWith(letterSpacing: 2),
          ),
        ),
        Text(hint),
      ],
    );
  }
}

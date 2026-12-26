import 'package:material_ui/material_ui.dart';

/// The short code that people can read to each other to find a report.
class ReportCode extends StatelessWidget {
  const ReportCode(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Report code', style: text.titleMedium),
        // Read out letter by letter instead of as a word.
        Text(
          code,
          semanticsLabel: code.replaceAll('-', '').split('').join(' '),
          style: text.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        const Text('Say this code to help others find your report.'),
      ],
    );
  }
}

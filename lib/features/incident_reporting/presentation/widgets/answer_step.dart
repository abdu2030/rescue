import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_space.dart';

/// One question about a report. One tap answers it.
class AnswerStep extends StatelessWidget {
  const AnswerStep({
    super.key,
    required this.question,
    this.note,
    this.columns = 1,
    required this.answers,
    this.unknown,
  });

  final String question;

  /// Examples that explain the question.
  final String? note;
  final int columns;
  final List<Choice> answers;

  /// Takes an earlier answer back. Null when there must be an answer.
  final Choice? unknown;

  @override
  Widget build(BuildContext context) => RescuePageScaffold(
    children: [
      ScreenHeading(question),
      if (note case final note?) ...[
        const SizedBox(height: RescueSpace.s),
        Text(note),
      ],
      const SizedBox(height: RescueSpace.edge),
      Choices(answers, columns: columns),
      if (unknown case final unknown?) ...[
        const SizedBox(height: RescueSpace.s),
        Choices([unknown]),
      ],
    ],
  );
}

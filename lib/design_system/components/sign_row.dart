import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';

/// Rows that belong together, below a thick line.
class SignRows extends StatelessWidget {
  const SignRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: Theme.of(context).colorScheme.outline,
          width: RescueRule.part,
        ),
      ),
    ),
    child: Column(children: children),
  );
}

/// How far something came: a small round mark and the words for it.
class SignState {
  const SignState(this.text, {required this.icon, required this.tone});

  final String text;
  final IconData icon;
  final RescueTone tone;
}

/// [state] on a line of its own.
class SignStateLine extends StatelessWidget {
  const SignStateLine(this.state, {super.key});

  final SignState state;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: RescueSpace.xs + 2,
    children: [
      ToneSign.mark(icon: state.icon, tone: state.tone),
      Expanded(child: Text(state.text)),
    ],
  );
}

/// A clear sign with its word. An arrow shows that the row can be pressed.
class SignRow extends StatelessWidget {
  const SignRow({
    super.key,
    required this.icon,
    required this.title,
    this.code,
    this.details = const [],
    this.state,
    this.note,
    this.tone = RescueTone.info,
    this.onTap,
    this.action,
  });

  final IconData icon;
  final String title;

  /// Stays in one piece, because a code in two parts is easy to misread.
  final String? code;
  final List<String> details;
  final SignState? state;

  /// Less important than the details, such as the time.
  final String? note;
  final RescueTone tone;
  final VoidCallback? onTap;

  /// A button that belongs to this row.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: RescueSpace.s,
          children: [
            for (final text in [title, ?code])
              Text(text, style: theme.textTheme.titleMedium),
          ],
        ),
        for (final detail in details) Text(detail),
        if (state case final state?) SignStateLine(state),
        if (note case final note?) Text(note, style: theme.textTheme.bodySmall),
      ],
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: RescueSpace.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          ToneSign(icon: icon, tone: tone),
          // One line of text is in the middle of the sign, more begin at its
          // top.
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: ToneSign.size),
              alignment: AlignmentDirectional.centerStart,
              child: words,
            ),
          ),
          if (onTap != null)
            const SizedBox(
              height: ToneSign.size,
              child: Icon(RescueIcons.next),
            ),
        ],
      ),
    );
    return Ink(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: InkWell(onTap: onTap, child: row),
          ),
          if (action case final action?)
            Padding(
              padding: const EdgeInsets.only(bottom: RescueSpace.m),
              child: action,
            ),
        ],
      ),
    );
  }
}

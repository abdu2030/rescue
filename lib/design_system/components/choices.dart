import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';

class Choice {
  const Choice(this.label, {this.icon, required this.onTap});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;
}

/// Large buttons next to each other, one of which answers a question. With
/// large text, or with a word that would break, they are below each other.
class Choices extends StatelessWidget {
  const Choices(this.choices, {super.key, this.columns = 1});

  static const _iconSize = 28.0;

  final List<Choice> choices;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width =
          (constraints.maxWidth - (columns - 1) * RescueSpace.s) / columns;
      return _Grid(
        columns: _isLarge(context) || !_fits(context, width) ? 1 : columns,
        gap: RescueSpace.s,
        children: [for (final choice in choices) _button(context, choice)],
      );
    },
  );

  bool _fits(BuildContext context, double width) {
    const frame = 2 * RescueRule.part;
    return choices.every((choice) {
      final words = TextPainter(
        text: TextSpan(
          text: choice.label,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final longest = words.minIntrinsicWidth;
      words.dispose();
      final icon = choice.icon == null ? 0 : _iconSize + RescueSpace.s;
      return longest + icon + 2 * RescueSpace.m + frame <= width;
    });
  }

  Widget _button(BuildContext context, Choice choice) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 60),
      padding: const EdgeInsets.symmetric(
        horizontal: RescueSpace.m,
        vertical: RescueSpace.xs,
      ),
      alignment: AlignmentDirectional.centerStart,
    ),
    onPressed: choice.onTap,
    child: Row(
      spacing: RescueSpace.s,
      children: [
        if (choice.icon case final icon?) Icon(icon, size: _iconSize),
        Expanded(
          child: Text(
            choice.label,
            textAlign: choice.icon == null && columns > 2
                ? TextAlign.center
                : null,
          ),
        ),
      ],
    ),
  );
}

/// Signs next to each other, each with its word below it.
class SignKeys extends StatelessWidget {
  const SignKeys(this.choices, {super.key});

  final List<Choice> choices;

  @override
  Widget build(BuildContext context) => _Grid(
    columns: _isLarge(context) ? 2 : choices.length,
    gap: 0,
    children: [
      for (final choice in choices)
        MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: choice.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: RescueSpace.s),
                child: Column(
                  spacing: RescueSpace.xs,
                  children: [
                    if (choice.icon case final icon?)
                      ToneSign(icon: icon, tone: RescueTone.info),
                    Text(
                      choice.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

bool _isLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Every row is as high as its highest child.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.columns,
    required this.gap,
    required this.children,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: gap,
    children: [
      for (var first = 0; first < children.length; first += columns)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              for (var i = first; i < first + columns; i++)
                Expanded(
                  child: i < children.length ? children[i] : const SizedBox(),
                ),
            ],
          ),
        ),
    ],
  );
}

import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';
import 'tone_sign.dart';
import 'words_fit.dart';

class Choice {
  const Choice(
    this.label, {
    this.icon,
    this.tone = RescueTone.info,
    this.isSelected = false,
    required this.onTap,
  });

  final String label;
  final IconData? icon;

  /// The ground of [icon].
  final RescueTone tone;

  /// True for the answer that was given before.
  final bool isSelected;
  final VoidCallback onTap;
}

/// Large buttons next to each other, one of which answers a question. With
/// large text, or with a word that would break, they are below each other.
class Choices extends StatelessWidget {
  const Choices(this.choices, {super.key, this.columns = 1});

  final List<Choice> choices;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width =
          (constraints.maxWidth - (columns - 1) * RescueSpace.s) / columns;
      final hasIcon = choices.any((choice) => choice.icon != null);
      final hasMark = choices.any((choice) => choice.isSelected);
      final forWords =
          width -
          2 * (RescueSpace.m + RescueRule.frame) -
          (hasIcon ? _iconSize + RescueSpace.s : 0) -
          (hasMark ? _iconSize + RescueSpace.s : 0);
      return _Grid(
        columns:
            isLargeText(context) ||
                !wordsFit(
                  context,
                  choices.map((choice) => choice.label),
                  forWords,
                  Theme.of(context).textTheme.labelLarge,
                )
            ? 1
            : columns,
        gap: RescueSpace.s,
        children: [for (final choice in choices) _button(context, choice)],
      );
    },
  );

  Widget _button(BuildContext context, Choice choice) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        selected: choice.isSelected ? true : null,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 60),
            padding: const EdgeInsets.symmetric(
              horizontal: RescueSpace.m,
              vertical: RescueSpace.xs,
            ),
            alignment: AlignmentDirectional.centerStart,
            backgroundColor: choice.isSelected ? colors.primary : null,
            foregroundColor: choice.isSelected
                ? colors.onPrimary
                : colors.onSurface,
          ),
          onPressed: choice.onTap,
          child: Row(
            spacing: RescueSpace.s,
            children: [
              if (choice.icon case final icon?)
                choice.tone == RescueTone.info
                    ? Icon(
                        icon,
                        size: _iconSize,
                        color: choice.isSelected ? null : colors.primary,
                      )
                    : ToneSign(
                        icon: icon,
                        tone: choice.tone,
                        extent: _iconSize,
                      ),
              Expanded(
                child: Text(
                  choice.label,
                  textAlign: choice.icon == null && columns > 2
                      ? TextAlign.center
                      : null,
                ),
              ),
              if (choice.isSelected)
                const Icon(RescueIcons.confirm, size: _iconSize),
            ],
          ),
        ),
      ),
    );
  }
}

/// All kinds of something as large signs from edge to edge, with thin lines
/// between them. One tap chooses.
class SignGrid extends StatelessWidget {
  const SignGrid(this.choices, {super.key});

  final List<Choice> choices;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final words = Theme.of(context).textTheme.titleMedium;
      final isWide = wordsFit(
        context,
        choices.map((choice) => choice.label),
        constraints.maxWidth / 2 - 2 * RescueSpace.edge - RescueRule.row,
        words,
      );
      final line = BorderSide(
        color: Theme.of(context).colorScheme.outline,
        width: RescueRule.row,
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: line.copyWith(width: RescueRule.part)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: RescueRule.part),
          child: _Grid(
            columns: isWide ? 2 : 1,
            gap: 0,
            isLastWide: true,
            children: [
              for (final (index, choice) in choices.indexed)
                _sign(
                  context,
                  choice,
                  isWide: isWide,
                  border: BorderDirectional(
                    bottom: line,
                    end: isWide && index.isEven && index != choices.length - 1
                        ? line
                        : BorderSide.none,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _sign(
    BuildContext context,
    Choice choice, {
    required bool isWide,
    required BorderDirectional border,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = choice.isSelected ? colors.onPrimary : colors.onSurface;
    final word = Text(
      choice.label,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
    );
    final signs = [
      if (choice.icon case final icon?) ToneSign(icon: icon, tone: choice.tone),
      if (choice.isSelected) Icon(RescueIcons.confirm, color: color),
    ];
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: choice.isSelected ? true : null,
        child: Ink(
          decoration: BoxDecoration(
            color: choice.isSelected ? colors.primary : null,
            border: border,
          ),
          child: InkWell(
            onTap: choice.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: RescueSpace.edge,
                vertical: RescueSpace.m,
              ),
              child: isWide
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: RescueSpace.xs,
                      children: [
                        Row(spacing: RescueSpace.s, children: signs),
                        word,
                      ],
                    )
                  : Row(
                      spacing: RescueSpace.m,
                      children: [
                        ...signs,
                        Expanded(child: word),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Signs next to each other, each with its word below it.
class SignKeys extends StatelessWidget {
  const SignKeys(this.choices, {super.key});

  final List<Choice> choices;

  @override
  Widget build(BuildContext context) => _Grid(
    columns: isLargeText(context) ? 2 : choices.length,
    gap: 0,
    children: [
      for (final choice in choices)
        MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: choice.onTap,
              borderRadius: RescueCorner.pressable,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: RescueSpace.s),
                child: Column(
                  spacing: RescueSpace.xs,
                  children: [
                    if (choice.icon case final icon?)
                      ToneSign(
                        icon: icon,
                        tone: choice.tone,
                        extent: ToneSign.largeSize,
                      ),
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

const _iconSize = 32.0;

/// Every row is as high as its highest child.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.columns,
    required this.gap,
    this.isLastWide = false,
    required this.children,
  });

  final int columns;
  final double gap;

  /// A single child in the last row takes the whole width.
  final bool isLastWide;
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
                if (i < children.length)
                  Expanded(child: children[i])
                else if (!isLastWide)
                  const Expanded(child: SizedBox()),
            ],
          ),
        ),
    ],
  );
}

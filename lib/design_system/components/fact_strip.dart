import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_space.dart';

/// A figure or code with a few words about it.
class Fact {
  const Fact(this.value, this.label) : isCode = false;

  /// Read out letter by letter instead of as a word.
  const Fact.code(this.value, this.label) : isCode = true;

  final String value;
  final String label;
  final bool isCode;
}

/// The most important facts next to each other, or with large text below each
/// other.
class FactStrip extends StatelessWidget {
  const FactStrip(this.facts, {super.key});

  final List<Fact> facts;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final part = BorderSide(color: colors.outline, width: RescueRule.part);
    final row = BorderSide(color: colors.outlineVariant);
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 13;

    Widget fact(int index, {required bool isBelow}) {
      final isFirst = index == 0;
      return Container(
        padding: EdgeInsetsDirectional.only(
          start: isBelow || isFirst ? 0 : RescueSpace.m,
          end: RescueSpace.s,
          top: RescueSpace.s,
          bottom: RescueSpace.s,
        ),
        decoration: BoxDecoration(
          border: isFirst
              ? null
              : isBelow
              ? Border(top: row)
              : BorderDirectional(start: row),
        ),
        child: _FactText(facts[index]),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(top: part, bottom: part),
      ),
      child: isLarge
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < facts.length; i++) fact(i, isBelow: true),
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < facts.length; i++)
                    Expanded(child: fact(i, isBelow: false)),
                ],
              ),
            ),
    );
  }
}

class _FactText extends StatelessWidget {
  const _FactText(this.fact);

  final Fact fact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One line, because a code in two parts is easy to misread.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              fact.value,
              semanticsLabel: fact.isCode
                  ? fact.value.replaceAll('-', '').split('').join(' ')
                  : null,
              style: text.headlineSmall?.copyWith(
                letterSpacing: fact.isCode ? 1 : null,
              ),
            ),
          ),
          Text(fact.label, style: text.bodySmall),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/emergency_number.dart';
import '../number_texts.dart';

/// Shows a number in the phone app. Returns false when that is not possible.
typedef OpenDialer = Future<bool> Function(String number);

/// The emergency numbers next to each other, or with large text below each
/// other. The app never calls by itself.
class CallRow extends StatelessWidget {
  const CallRow({
    super.key,
    required this.list,
    required this.openDialer,
    required this.onAbout,
  });

  final EmergencyNumberList list;
  final OpenDialer openDialer;

  /// Shows where the numbers come from.
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final colors = Theme.of(context).colorScheme;
    final thick = BorderSide(color: colors.outline, width: RescueRule.part);
    final thin = BorderSide(color: colors.outlineVariant);
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 13;
    final keys = [
      for (final (i, number) in list.numbers.indexed)
        Ink(
          decoration: BoxDecoration(
            border: i == 0
                ? null
                : isLarge
                ? Border(top: thin)
                : BorderDirectional(start: thin),
          ),
          child: _key(context, number, isLarge),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            texts.callFirst,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: RescueSpace.s),
        Ink(
          decoration: BoxDecoration(
            border: Border(top: thick, bottom: thick),
          ),
          child: isLarge
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: keys,
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final key in keys) Expanded(child: key)],
                  ),
                ),
        ),
        InkWell(
          onTap: onAbout,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              texts.numbersFor(list.region),
              style: const TextStyle(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ],
    );
  }

  Widget _key(BuildContext context, EmergencyNumber number, bool isLarge) {
    final text = Theme.of(context).textTheme;
    final service = serviceText(context.texts, number.service);
    return Semantics(
      button: true,
      label: context.texts.callNumber(
        service,
        number.number.split('').join(' '),
      ),
      excludeSemantics: true,
      onTap: () => _open(context, number),
      child: InkWell(
        onTap: () => _open(context, number),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: RescueSpace.xs,
            vertical: RescueSpace.s,
          ),
          child: Flex(
            direction: isLarge ? Axis.horizontal : Axis.vertical,
            spacing: isLarge ? RescueSpace.edge : 0,
            children: [
              SizedBox(
                width: isLarge ? 64 : null,
                child: Text(
                  number.number,
                  // Large already.
                  textScaler: TextScaler.noScaling,
                  style: text.headlineLarge,
                ),
              ),
              if (isLarge)
                Expanded(child: Text(service))
              else
                // One word. A longer language gets smaller letters, not a break.
                FittedBox(fit: BoxFit.scaleDown, child: Text(service)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, EmergencyNumber number) async {
    final isOpen = await openDialer(number.number);
    if (isOpen || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.texts.callNotPossible(number.number))),
    );
  }
}

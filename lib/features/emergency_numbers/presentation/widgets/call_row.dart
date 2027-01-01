import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_icons.dart';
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
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 13;
    final keys = [
      for (final number in list.toCall) _key(context, number, isLarge),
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
        if (isLarge)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RescueSpace.s,
            children: keys,
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: RescueSpace.s,
              children: [for (final key in keys) Expanded(child: key)],
            ),
          ),
        InkWell(
          onTap: onAbout,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              texts.numbersFor(list.region),
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _key(BuildContext context, EmergencyNumber number, bool isLarge) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final service = serviceText(context.texts, number.service);
    final digits = Text(
      number.number,
      // Large already.
      textScaler: TextScaler.noScaling,
      style: text.headlineLarge?.copyWith(color: colors.onSecondaryContainer),
    );
    final call = Icon(
      RescueIcons.call,
      size: 20,
      color: colors.onSecondaryContainer,
    );
    return Semantics(
      button: true,
      label: context.texts.callNumber(
        service,
        number.number.split('').join(' '),
      ),
      excludeSemantics: true,
      onTap: () => _open(context, number),
      child: Material(
        color: colors.secondaryContainer,
        borderRadius: RescueCorner.pressable,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, number),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isLarge ? RescueSpace.m : RescueSpace.xs,
              vertical: RescueSpace.s,
            ),
            child: isLarge
                ? Row(
                    spacing: RescueSpace.m,
                    children: [
                      // Most have three digits. A longer one gets smaller.
                      SizedBox(
                        width: 64,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: digits,
                        ),
                      ),
                      Expanded(child: Text(service)),
                      call,
                    ],
                  )
                : Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: RescueSpace.xs,
                          children: [call, digits],
                        ),
                      ),
                      // One word. A longer language gets smaller letters, not
                      // a break.
                      FittedBox(fit: BoxFit.scaleDown, child: Text(service)),
                    ],
                  ),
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

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/emergency_number.dart';
import '../number_texts.dart';

/// Where each number comes from, and when it was checked.
class EmergencyNumbersPage extends StatelessWidget {
  const EmergencyNumbersPage({super.key, required this.list});

  final EmergencyNumberList list;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final formats = MaterialLocalizations.of(context);
    return RescueDetailPage(
      title: texts.numbersTitle,
      children: [
        Text(texts.numbersIntro(list.region)),
        const SizedBox(height: RescueSpace.edge),
        SignRows(
          children: [
            for (final number in list.numbers)
              SignRow(
                icon: serviceIcon(number.service),
                tone: serviceTone(number.service),
                title: serviceText(texts, number.service),
                code: number.number,
                details: [
                  number.isConfirmedByService
                      ? texts.numberConfirmed
                      : texts.numberNotConfirmed,
                  texts.numberSource(number.source),
                ],
                note: texts.numberChecked(
                  formats.formatShortDate(number.checkedOn),
                ),
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.edge),
        InfoBand(
          icon: RescueIcons.info,
          title: texts.homeNoReplacement,
          body: texts.numbersNoCall,
          tone: RescueTone.info,
        ),
      ],
    );
  }
}

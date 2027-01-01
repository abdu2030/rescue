import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/reading_place.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../widgets/example_alert.dart';

/// Call, warning, report, SOS. In this order, on one small screen.
class EmergencyHomeScreen extends StatelessWidget {
  const EmergencyHomeScreen({
    super.key,
    required this.showsExamples,
    required this.activeSos,
    required this.callRow,
    required this.alerts,
    required this.sosField,
    required this.onReport,
  });

  /// Shows an invented alert, which must never be taken for a real one.
  final bool showsExamples;

  /// Empty while no SOS is active.
  final Widget activeSos;
  final Widget callRow;

  /// Empty while there is no alert.
  final Widget alerts;

  /// Always in the same place and within reach of the thumb, however large the
  /// text is.
  final Widget sosField;

  /// Gets null when the person must choose from all kinds.
  final ValueChanged<IncidentType?> onReport;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    Choice sign(IncidentType type, String label) => Choice(
      label,
      icon: RescueIcons.forIncident(type.name),
      tone: RescueTone.forIncident(type.name),
      onTap: () => onReport(type),
    );
    return Column(
      children: [
        Expanded(
          child: ReadingPlace(
            ReadingPlace.page,
            child: RescuePageScaffold(
              band: activeSos,
              children: [
                callRow,
                alerts,
                if (showsExamples) ...[
                  const ExampleAlert(),
                  const SizedBox(height: RescueSpace.edge),
                ],
                const SizedBox(height: RescueSpace.xs),
                SectionTitle(texts.reportSeen),
                SignKeys([
                  sign(IncidentType.flood, texts.incidentType('flood')),
                  sign(IncidentType.fire, texts.incidentType('fire')),
                  sign(IncidentType.medical, texts.reportInjury),
                  Choice(
                    texts.reportOther,
                    icon: RescueIcons.more,
                    onTap: () => onReport(null),
                  ),
                ]),
                const SizedBox(height: RescueSpace.s),
                Text(texts.homeNoReplacement),
              ],
            ),
          ),
        ),
        ReadingPlace(ReadingPlace.sos, child: sosField),
      ],
    );
  }
}

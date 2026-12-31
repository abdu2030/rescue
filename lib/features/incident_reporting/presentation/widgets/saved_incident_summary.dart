import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/sender_quota.dart';
import '../../../../design_system/components/fact_strip.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/relay_line.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/entities/saved_incident.dart';

/// What is true about delivery, and the short code that people can read out.
class SavedIncidentSummary extends StatelessWidget {
  const SavedIncidentSummary({
    super.key,
    required this.incident,
    required this.way,
  });

  final SavedIncident incident;

  /// What is proven about it. Null until that is read.
  final Widget? way;

  String _note(BuildContext context) {
    final texts = context.texts;
    if (!ReportTravel.of(context).works) return texts.stateQueuedNote;
    final now = DateTime.now();
    final time = clockText(context, now.add(incident.waitsFor), now);
    return [
      texts.travelQueuedNote,
      if (incident.waitsForTurn)
        texts.reportWaitsTurn(SenderQuota.reportsPerDay, time),
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (way case final way?) way else ..._justSaved(context),
        const SizedBox(height: RescueSpace.edge),
        FactStrip([
          Fact.code(incident.shortCode, texts.factCode),
          if (incident.batteryPercent case final percent?)
            Fact(texts.percent(percent), texts.factBattery),
        ]),
        const SizedBox(height: RescueSpace.edge),
        Text(texts.savedFollow),
        if (incident.isExercise) ...[
          const SizedBox(height: RescueSpace.edge),
          InfoBand(
            icon: RescueIcons.practice,
            title: texts.practiceTitle,
            body: texts.practiceNote,
            tone: RescueTone.exercise,
          ),
        ],
      ],
    );
  }

  /// Nothing was passed on in the first moment.
  List<Widget> _justSaved(BuildContext context) {
    final texts = context.texts;
    return [
      InfoBand(
        icon: RescueIcons.savedHere,
        title: texts.stateQueued,
        body: _note(context),
        tone: RescueTone.warning,
      ),
      const SizedBox(height: RescueSpace.edge),
      RelayLine([
        RelayStep(
          title: texts.relayPhone,
          details: [texts.relaySaved],
          isProven: true,
        ),
        for (final stop in [
          texts.relayPhones(0),
          texts.relayInternet,
          texts.relayCentre,
          texts.relayCoordinator,
        ])
          RelayStep(title: stop, details: [texts.relayNotYet], isProven: false),
      ]),
    ];
  }
}

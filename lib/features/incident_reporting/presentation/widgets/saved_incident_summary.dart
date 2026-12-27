import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/report_code.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/saved_incident.dart';

/// The short code people can read out, and what is true about delivery.
class SavedIncidentSummary extends StatelessWidget {
  const SavedIncidentSummary({super.key, required this.incident});

  final SavedIncident incident;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReportCode(
          incident.shortCode,
          label: texts.reportCode,
          hint: texts.reportCodeHint,
        ),
        const SizedBox(height: 8),
        Text(texts.savedFollow),
        const SizedBox(height: 16),
        StatusStrip(
          icon: RescueIcons.savedHere,
          label: texts.missingRelay,
          message: texts.stateQueuedNote,
          tone: RescueTone.warning,
        ),
        if (incident.isExercise)
          StatusStrip(
            icon: RescueIcons.practice,
            label: texts.practiceTitle,
            message: texts.practiceNote,
            tone: RescueTone.exercise,
          ),
      ],
    );
  }
}

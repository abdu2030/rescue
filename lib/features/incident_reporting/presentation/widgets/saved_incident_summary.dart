import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/report_code.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/saved_incident.dart';

/// The short code people can read out, and what is true about delivery.
class SavedIncidentSummary extends StatelessWidget {
  const SavedIncidentSummary({super.key, required this.incident});

  final SavedIncident incident;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReportCode(
          incident.shortCode,
          label: 'Report code',
          hint: 'Say this code to help others find your report.',
        ),
        const SizedBox(height: 8),
        const Text('You can follow, correct, or cancel it under My reports.'),
        const SizedBox(height: 16),
        const StatusStrip(
          icon: RescueIcons.savedHere,
          label: 'Not passed on yet',
          message:
              'Only this phone has it. This version cannot pass reports on yet, so call an official emergency number if you can.',
          tone: RescueTone.warning,
        ),
        if (incident.isExercise)
          const StatusStrip(
            icon: RescueIcons.practice,
            label: 'Practice version',
            message: 'This is marked as an exercise, not as a real emergency.',
            tone: RescueTone.exercise,
          ),
      ],
    );
  }
}

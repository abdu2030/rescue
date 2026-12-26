import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/saved_incident.dart';

/// The short code people can read out, and what is true about delivery.
class SavedIncidentSummary extends StatelessWidget {
  const SavedIncidentSummary({super.key, required this.incident});

  final SavedIncident incident;

  @override
  Widget build(BuildContext context) {
    final code = incident.shortCode;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Report code', style: text.titleMedium),
        // Read out letter by letter instead of as a word.
        Text(
          code,
          semanticsLabel: code.replaceAll('-', '').split('').join(' '),
          style: text.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        const Text('Say this code to help others find your report.'),
        const SizedBox(height: 16),
        const StatusStrip(
          icon: Icons.phonelink_lock_outlined,
          label: 'Not passed on yet',
          message:
              'Only this phone has it. This version cannot pass reports on yet, so call an official emergency number if you can.',
          tone: RescueTone.warning,
        ),
        if (incident.isExercise)
          const StatusStrip(
            icon: Icons.school_outlined,
            label: 'Practice version',
            message: 'This is marked as an exercise, not as a real emergency.',
            tone: RescueTone.info,
          ),
      ],
    );
  }
}

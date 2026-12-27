import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/action_bar.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/saved_incident.dart';
import '../widgets/saved_incident_summary.dart';

class OfflineConfirmationScreen extends StatelessWidget {
  const OfflineConfirmationScreen({
    super.key,
    required this.incident,
    required this.onSos,
  });

  final SavedIncident incident;
  final VoidCallback onSos;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Scaffold(
      appBar: RescueAppBar(texts.savedTitle),
      body: RescuePageScaffold(
        children: [
          ScreenHeading(texts.savedHeading),
          const SizedBox(height: 16),
          SavedIncidentSummary(incident: incident),
        ],
      ),
      bottomNavigationBar: ActionBar(
        sosLabel: texts.sosTitle,
        onSos: onSos,
        child: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(texts.closePage),
        ),
      ),
    );
  }
}

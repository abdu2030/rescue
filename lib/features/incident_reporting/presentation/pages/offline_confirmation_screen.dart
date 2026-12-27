import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/saved_incident.dart';
import '../widgets/saved_incident_summary.dart';

class OfflineConfirmationScreen extends StatelessWidget {
  const OfflineConfirmationScreen({super.key, required this.incident});

  final SavedIncident incident;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Scaffold(
      appBar: RescueAppBar(texts.savedTitle),
      body: RescuePageScaffold(
        children: [
          ScreenHeading(texts.savedHeading),
          const SizedBox(height: 20),
          SavedIncidentSummary(incident: incident),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(RescueIcons.confirm),
              label: Text(texts.returnHome),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../domain/entities/saved_incident.dart';
import '../widgets/saved_incident_summary.dart';

class OfflineConfirmationScreen extends StatelessWidget {
  const OfflineConfirmationScreen({super.key, required this.incident});

  final SavedIncident incident;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report saved')),
      body: RescuePageScaffold(
        children: [
          Text(
            'Saved securely on this phone.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 20),
          SavedIncidentSummary(incident: incident),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.check_outlined),
              label: const Text('Return home'),
            ),
          ),
        ],
      ),
    );
  }
}

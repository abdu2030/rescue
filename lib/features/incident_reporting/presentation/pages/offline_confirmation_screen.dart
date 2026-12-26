import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../delivery_tracking/presentation/widgets/delivery_status_timeline.dart';

class OfflineConfirmationScreen extends StatelessWidget {
  const OfflineConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report saved')),
      body: RescuePageScaffold(
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: RescueColors.safe,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            'Saved securely on this phone.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'RescueMesh is looking for a delivery route. This does not mean the report has been received by emergency authorities.',
          ),
          const SizedBox(height: 20),
          const DeliveryStatusTimeline(),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.check_outlined),
            label: const Text('Return home'),
          ),
        ],
      ),
    );
  }
}

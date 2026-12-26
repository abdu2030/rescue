import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../delivery_tracking/presentation/widgets/delivery_status_timeline.dart';

class GuestSosConfirmationScreen extends StatelessWidget {
  const GuestSosConfirmationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SOS saved')),
      body: RescuePageScaffold(
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: RescueColors.safe,
            size: 56,
          ),
          const SizedBox(height: 16),
          Text(
            'Guest SOS saved on this phone',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'RescueMesh is looking for internet or mesh delivery. This does not mean emergency authorities have received it.',
          ),
          const SizedBox(height: 16),
          const StatusStrip(
            icon: Icons.wifi_off_outlined,
            label: 'Waiting for delivery route',
            message: 'Keep the phone nearby and charged if it is safe.',
            tone: RescueTone.warning,
          ),
          const InfoBand(
            icon: Icons.person_outline,
            title: 'Minimal guest report',
            body:
                'The SOS includes emergency priority, approximate location when available, and guest reporter scope only.',
            tone: RescueTone.info,
          ),
          const SizedBox(height: 16),
          const ReviewRow('Incident type', 'Emergency SOS', Icons.sos_outlined),
          const ReviewRow(
            'Urgency',
            'Life-threatening',
            Icons.priority_high_outlined,
          ),
          const ReviewRow(
            'Location',
            'Approximate location requested',
            Icons.place_outlined,
          ),
          const ReviewRow('Identity', 'Guest reporter', Icons.badge_outlined),
          const SizedBox(height: 16),
          const DeliveryStatusTimeline(),
          const SizedBox(height: 20),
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

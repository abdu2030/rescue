import 'package:material_ui/material_ui.dart';

import '../../../../design_system/tokens/rescue_colors.dart';
import '../../domain/entities/delivery_event.dart';

class DeliveryStatusTimeline extends StatelessWidget {
  const DeliveryStatusTimeline({super.key});

  static const events = [
    DeliveryEvent(
      stage: DeliveryStage.draft,
      title: 'Draft',
      time: '14:16',
      source: 'This phone',
      note: 'Initial report started.',
    ),
    DeliveryEvent(
      stage: DeliveryStage.savedOnDevice,
      title: 'Saved securely on this phone',
      time: '14:18',
      source: 'This phone',
      note: 'Encrypted local copy created.',
    ),
    DeliveryEvent(
      stage: DeliveryStage.waitingForConnection,
      title: 'Waiting for a connection',
      time: '14:18',
      source: 'Mesh service',
      note: 'No internet available.',
    ),
    DeliveryEvent(
      stage: DeliveryStage.sharedWithNearbyDevice,
      title: 'Shared with a nearby RescueMesh device',
      time: '14:24',
      source: 'Nearby trusted phone',
      note: 'This is not authority acknowledgement.',
    ),
    DeliveryEvent(
      stage: DeliveryStage.forwardedThroughMesh,
      title: 'Forwarded through the mesh',
      time: '14:31',
      source: 'Carrier device',
      note: 'Looking for an internet gateway.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < events.length; i++)
          _TimelineRow(event: events[i], isLast: i == events.length - 1),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.event, required this.isLast});

  final DeliveryEvent event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: RescueColors.info,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _iconFor(event.stage),
                  color: Colors.white,
                  size: 20,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text('${event.time} - ${event.source}'),
                  const SizedBox(height: 4),
                  Text(event.note),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(DeliveryStage stage) => switch (stage) {
    DeliveryStage.draft => Icons.edit_note_outlined,
    DeliveryStage.savedOnDevice => Icons.lock_outline,
    DeliveryStage.waitingForConnection => Icons.wifi_off_outlined,
    DeliveryStage.sharedWithNearbyDevice => Icons.devices_other_outlined,
    DeliveryStage.forwardedThroughMesh => Icons.hub_outlined,
  };
}

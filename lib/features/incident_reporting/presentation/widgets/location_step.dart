import 'package:flutter/material.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class LocationStep extends StatelessWidget {
  const LocationStep({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const modes = [
      'Use precise location',
      'Share approximate location',
      'Select manually on map',
      'Continue without location',
    ];
    return RescuePageScaffold(
      children: [
        Text(
          'Confirm location',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const InfoBand(
          icon: Icons.my_location_outlined,
          title: 'Estimated location',
          body:
              'Kazanchis, Addis Ababa\nAccuracy: approximately 18 metres\nCaptured at 14:21 from GPS',
          tone: RescueTone.safe,
        ),
        const SizedBox(height: 16),
        const MapPreview(),
        const SizedBox(height: 16),
        RadioGroup<String>(
          groupValue: selected,
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          child: Column(
            children: [
              for (final mode in modes)
                RadioListTile<String>(
                  value: mode,
                  title: Text(mode),
                  subtitle: mode == 'Continue without location'
                      ? const Text(
                          'Emergency reporting can continue, but help may be delayed.',
                        )
                      : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

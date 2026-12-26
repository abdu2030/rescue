import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/map_preview.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class LocationStep extends StatelessWidget {
  const LocationStep({
    super.key,
    required this.selected,
    required this.source,
    required this.accuracyMeters,
    required this.onChanged,
    required this.onSourceChanged,
    required this.onAccuracyChanged,
  });

  final String selected;
  final String source;
  final int accuracyMeters;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSourceChanged;
  final ValueChanged<int> onAccuracyChanged;

  @override
  Widget build(BuildContext context) {
    const modes = [
      'Use precise location',
      'Share approximate location',
      'Select manually on map',
      'Continue without location',
    ];
    const sources = [
      'Device GPS',
      'Network estimate',
      'Manual map pin',
      'Reporter description',
      'Unknown',
    ];

    return RescuePageScaffold(
      children: [
        Text(
          'Confirm location',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        InfoBand(
          icon: Icons.my_location_outlined,
          title: 'Estimated location',
          body:
              'Kazanchis, Addis Ababa\nSource: $source\nAccuracy: approximately $accuracyMeters metres',
          tone: accuracyMeters <= 50 ? RescueTone.safe : RescueTone.warning,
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
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('Location source and accuracy'),
          subtitle: const Text('Adjust if the estimate is wrong'),
          children: [
            DropdownButtonFormField<String>(
              initialValue: source,
              decoration: const InputDecoration(labelText: 'Location source'),
              items: [
                for (final source in sources)
                  DropdownMenuItem(value: source, child: Text(source)),
              ],
              onChanged: (value) {
                if (value != null) onSourceChanged(value);
              },
            ),
            const SizedBox(height: 16),
            Text('Accuracy radius: $accuracyMeters metres'),
            Slider(
              value: accuracyMeters.toDouble(),
              min: 10,
              max: 1000,
              divisions: 99,
              label: '$accuracyMeters m',
              onChanged: (value) => onAccuracyChanged(value.round()),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ],
    );
  }
}

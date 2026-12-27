import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class DetailsStep extends StatelessWidget {
  const DetailsStep({
    super.key,
    required this.description,
    required this.urgency,
    required this.people,
    required this.injured,
    required this.needs,
    required this.hazard,
    required this.reportedAtLabel,
    required this.visibilityPreference,
    required this.onDescription,
    required this.onUrgency,
    required this.onPeople,
    required this.onInjured,
    required this.onNeeds,
    required this.onHazard,
    required this.onRefreshTimestamp,
    required this.onVisibilityPreference,
  });

  final String description;
  final String urgency;
  final int people;
  final bool injured;
  final bool needs;
  final bool hazard;
  final String reportedAtLabel;
  final String visibilityPreference;
  final ValueChanged<String> onDescription;
  final ValueChanged<String> onUrgency;
  final ValueChanged<int> onPeople;
  final ValueChanged<bool> onInjured;
  final ValueChanged<bool> onNeeds;
  final ValueChanged<bool> onHazard;
  final VoidCallback onRefreshTimestamp;
  final ValueChanged<String> onVisibilityPreference;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const ScreenHeading('Essential details'),
        const SizedBox(height: 8),
        const Text(
          'Capture the minimum useful report first. Extra sharing choices stay available below.',
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: description,
          minLines: 3,
          maxLines: 5,
          maxLength: 2000,
          decoration: const InputDecoration(
            labelText: 'What happened?',
            hintText: 'Example: A minibus rolled over near the intersection.',
          ),
          textInputAction: TextInputAction.newline,
          onChanged: onDescription,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: urgency,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'How urgent is it?'),
          items: const [
            DropdownMenuItem(
              value: 'Life-threatening',
              child: Text('Life-threatening'),
            ),
            DropdownMenuItem(
              value: 'High urgency',
              child: Text('High urgency'),
            ),
            DropdownMenuItem(
              value: 'Needs help soon',
              child: Text('Needs help soon'),
            ),
            DropdownMenuItem(
              value: 'Information only',
              child: Text('Information only'),
            ),
          ],
          onChanged: (value) {
            if (value != null) onUrgency(value);
          },
        ),
        const SizedBox(height: 16),
        Text('People affected: $people'),
        Slider(
          value: people.toDouble(),
          min: 1,
          max: 20,
          divisions: 19,
          label: '$people',
          onChanged: (value) => onPeople(value.round()),
        ),
        SwitchListTile(
          value: injured,
          title: const Text('Someone is injured or trapped'),
          onChanged: onInjured,
        ),
        SwitchListTile(
          value: needs,
          title: const Text('Accessibility or medical needs'),
          subtitle: const Text(
            'Examples: wheelchair access, medication, child, elder.',
          ),
          onChanged: onNeeds,
        ),
        SwitchListTile(
          value: hazard,
          title: const Text('Immediate hazard nearby'),
          subtitle: const Text(
            'Examples: fire, flood water, unstable structure, violence.',
          ),
          onChanged: onHazard,
        ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('Timestamp and visibility'),
          subtitle: const Text('Optional controls for review before saving'),
          children: [
            InfoBand(
              icon: RescueIcons.time,
              title: 'Report timestamp',
              body: 'Captured at $reportedAtLabel',
              tone: RescueTone.info,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onRefreshTimestamp,
                icon: const Icon(RescueIcons.now),
                label: const Text('Use current time'),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: visibilityPreference,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Visibility preference',
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Share with authorised responders only',
                  child: Text('Authorised responders only'),
                ),
                DropdownMenuItem(
                  value: 'Share with nearby relay devices',
                  child: Text('Nearby relay devices'),
                ),
                DropdownMenuItem(
                  value: 'Public safety alert if approved',
                  child: Text('Public alert if approved'),
                ),
              ],
              onChanged: (value) {
                if (value != null) onVisibilityPreference(value);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../design_system/components/page_scaffold.dart';

class DetailsStep extends StatelessWidget {
  const DetailsStep({
    super.key,
    required this.urgency,
    required this.people,
    required this.injured,
    required this.needs,
    required this.hazard,
    required this.onUrgency,
    required this.onPeople,
    required this.onInjured,
    required this.onNeeds,
    required this.onHazard,
  });

  final String urgency;
  final int people;
  final bool injured;
  final bool needs;
  final bool hazard;
  final ValueChanged<String> onUrgency;
  final ValueChanged<int> onPeople;
  final ValueChanged<bool> onInjured;
  final ValueChanged<bool> onNeeds;
  final ValueChanged<bool> onHazard;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        Text(
          'Essential details',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Capture what responders need first. Optional information can be added later.',
        ),
        const SizedBox(height: 16),
        const TextField(
          minLines: 3,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: 'What happened?',
            hintText: 'Example: A minibus rolled over near the intersection.',
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: urgency,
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
      ],
    );
  }
}

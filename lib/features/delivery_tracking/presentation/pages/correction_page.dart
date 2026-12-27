import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../domain/entities/tracked_incident.dart';
import '../widgets/failure_dialog.dart';

/// Changes what a saved SOS or report says, as a new signed revision.
class CorrectionPage extends StatefulWidget {
  const CorrectionPage({
    super.key,
    required this.incident,
    required this.onSave,
  });

  final TrackedIncident incident;

  /// Throws if the correction could not be stored.
  final Future<void> Function(IncidentDetails corrected) onSave;

  @override
  State<CorrectionPage> createState() => _CorrectionPageState();
}

class _CorrectionPageState extends State<CorrectionPage> {
  static const _maxPeople = 999;

  late IncidentDetails _details = widget.incident.details;
  bool _isSaving = false;

  bool get _hasChanges =>
      widget.incident.details.differences(_details).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: RescueAppBar(
        widget.incident.isSos ? 'Correct SOS' : 'Correct report',
      ),
      // The button is part of the body, so that the keyboard cannot cover it.
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _form(context)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _hasChanges && !_isSaving ? _save : null,
                  icon: const Icon(RescueIcons.save),
                  label: const Text('Save correction'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final people = _details.peopleAffected;
    return RescuePageScaffold(
      children: [
        const Text(
          'Change only what is wrong or missing. What you saved before stays in the history.',
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: _details.place,
          minLines: 2,
          maxLines: 4,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'Place or landmark'),
          onChanged: (value) => _set(_details.copyWith(place: value)),
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: _details.description,
          minLines: 3,
          maxLines: 5,
          maxLength: 2000,
          decoration: const InputDecoration(labelText: 'What happened?'),
          onChanged: (value) => _set(_details.copyWith(description: value)),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'People affected: ${people ?? 'not given'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton.outlined(
              constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              tooltip: 'One fewer',
              onPressed: people == null || people <= 1
                  ? null
                  : () => _set(_details.copyWith(peopleAffected: people - 1)),
              icon: const Icon(RescueIcons.fewer),
            ),
            const SizedBox(width: 12),
            IconButton.outlined(
              constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              tooltip: 'One more',
              onPressed: people == _maxPeople
                  ? null
                  : () => _set(
                      _details.copyWith(peopleAffected: (people ?? 0) + 1),
                    ),
              icon: const Icon(RescueIcons.more),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasInjuredOrTrapped ?? false,
          title: const Text('Someone is injured or trapped'),
          onChanged: (value) =>
              _set(_details.copyWith(hasInjuredOrTrapped: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasAccessibilityNeeds ?? false,
          title: const Text('Accessibility or medical needs'),
          onChanged: (value) =>
              _set(_details.copyWith(hasAccessibilityNeeds: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasImmediateHazard ?? false,
          title: const Text('Immediate hazard nearby'),
          onChanged: (value) =>
              _set(_details.copyWith(hasImmediateHazard: value)),
        ),
      ],
    );
  }

  void _set(IncidentDetails details) => setState(() => _details = details);

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await widget.onSave(_details);
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (!mounted) return;
      setState(() => _isSaving = false);
      await showFailure(
        context,
        title: 'The correction was not saved',
        message: 'The report did not change. Try again.',
      );
    }
  }
}

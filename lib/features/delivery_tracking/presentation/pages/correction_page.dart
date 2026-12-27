import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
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
    final texts = context.texts;
    return Scaffold(
      appBar: RescueAppBar(
        widget.incident.isSos
            ? texts.correctionSosTitle
            : texts.correctionTitle,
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
                  label: Text(texts.correctionSave),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final texts = context.texts;
    final people = _details.peopleAffected;
    return RescuePageScaffold(
      children: [
        Text(texts.correctionIntro),
        const SizedBox(height: 16),
        if (widget.incident.isSos) ...[
          _choices(
            title: texts.questionWhat,
            value: _details.typeCode,
            choices: {
              for (final type in IncidentType.values)
                type.name: texts.incidentType(type.name),
            },
            onChanged: (type) => _set(_details.copyWith(typeCode: type)),
          ),
          _choices(
            title: texts.questionMove,
            value: _details.mobility,
            choices: {
              for (final mobility in PersonMobility.values)
                mobility: texts.mobility(mobility.name),
            },
            onChanged: (mobility) =>
                _set(_details.copyWith(mobility: mobility)),
          ),
        ],
        LabelledField(
          label: texts.placeLabel,
          field: TextFormField(
            initialValue: _details.place,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            onChanged: (value) => _set(_details.copyWith(place: value)),
          ),
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: texts.detailsDescription,
          field: TextFormField(
            initialValue: _details.description,
            minLines: 3,
            maxLines: 5,
            maxLength: 2000,
            onChanged: (value) => _set(_details.copyWith(description: value)),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          spacing: RescueSpace.m,
          children: [
            Expanded(
              child: Text(
                people == null
                    ? texts.peopleAffectedUnknown
                    : texts.peopleAffectedCount(people),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton.outlined(
              constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              tooltip: texts.correctionFewer,
              onPressed: people == null || people <= 1
                  ? null
                  : () => _set(
                      _details.copyWith(
                        peopleAffected: people - 1,
                        isPeopleMinimum: false,
                      ),
                    ),
              icon: const Icon(RescueIcons.fewer),
            ),
            IconButton.outlined(
              constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              tooltip: texts.correctionMore,
              onPressed: people == _maxPeople
                  ? null
                  : () => _set(
                      _details.copyWith(
                        peopleAffected: (people ?? 0) + 1,
                        isPeopleMinimum: false,
                      ),
                    ),
              icon: const Icon(RescueIcons.more),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasInjuredOrTrapped ?? false,
          title: Text(texts.injuredOrTrapped),
          onChanged: (value) =>
              _set(_details.copyWith(hasInjuredOrTrapped: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasAccessibilityNeeds ?? false,
          title: Text(texts.accessibilityNeeds),
          onChanged: (value) =>
              _set(_details.copyWith(hasAccessibilityNeeds: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _details.hasImmediateHazard ?? false,
          title: Text(texts.immediateHazard),
          onChanged: (value) =>
              _set(_details.copyWith(hasImmediateHazard: value)),
        ),
      ],
    );
  }

  Widget _choices<T>({
    required String title,
    required T? value,
    required Map<T, String> choices,
    required ValueChanged<T?> onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: RescueSpace.edge),
    child: RadioGroup<T>(
      groupValue: value,
      onChanged: onChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title),
          for (final MapEntry(key: choice, value: label) in choices.entries)
            RadioListTile<T>(
              contentPadding: EdgeInsets.zero,
              value: choice,
              title: Text(label),
            ),
        ],
      ),
    ),
  );

  void _set(IncidentDetails details) => setState(() => _details = details);

  Future<void> _save() async {
    final texts = context.texts;
    setState(() => _isSaving = true);
    try {
      await widget.onSave(_details);
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (!mounted) return;
      setState(() => _isSaving = false);
      await showFailure(
        context,
        title: texts.correctionNotSaved,
        message: texts.correctionNotSavedNote,
      );
    }
  }
}

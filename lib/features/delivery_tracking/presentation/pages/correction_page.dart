import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/entities/tracked_incident.dart';
import '../delivery_texts.dart';
import '../widgets/failure_dialog.dart';

/// Changes what a saved SOS or report says, as a new signed revision.
class CorrectionPage extends StatefulWidget {
  const CorrectionPage({
    super.key,
    required this.incident,
    required this.isAddition,
    required this.position,
    required this.onSave,
  });

  final TrackedIncident incident;

  /// True to say something new, false to change what was said.
  final bool isAddition;
  final PositionTools position;

  /// Throws if the correction could not be stored.
  final Future<void> Function(IncidentDetails corrected) onSave;

  @override
  State<CorrectionPage> createState() => _CorrectionPageState();
}

class _CorrectionPageState extends State<CorrectionPage> {
  static const _maxPeople = 999;

  late IncidentDetails _details = widget.incident.details;
  late final PositionSearch _search = widget.position.finder.search(
    start: _details.place,
    onChanged: _takePosition,
  );
  bool _isSaving = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What the report says already stays until there is another position.
  void _takePosition() {
    final found = _search.position;
    _set(
      _details.copyWith(
        place: _details.place.withPosition(
          found ?? _before.position,
          isWithheld: found == null && _before.isWithheld,
        ),
      ),
    );
  }

  ReportedPlace get _before => widget.incident.details.place;

  bool get _hasChanges =>
      widget.incident.details.differences(_details).isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Scaffold(
      appBar: RescueAppBar(
        widget.isAddition
            ? texts.reportAdd
            : widget.incident.isSos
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
                  label: Text(_saveText(texts)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The description can always grow, and a place has two parts.
  List<IncidentField> get _fields {
    if (!widget.isAddition) return widget.incident.saidFields;
    return [
      ...widget.incident.unsaidFields,
      if (!_before.isUnsaid && (!_before.hasWords || _before.position == null))
        IncidentField.place,
      if (widget.incident.details.description.isNotEmpty)
        IncidentField.description,
    ];
  }

  String _saveText(RescueLocalizations texts) => !widget.isAddition
      ? texts.correctionSave
      : widget.incident.isSos
      ? texts.additionSaveSos
      : texts.additionSave;

  Widget _form(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        Text(widget.isAddition ? texts.additionIntro : texts.correctionIntro),
        const SizedBox(height: RescueSpace.edge),
        for (final field in _fields) ...[
          _field(texts, field),
          const SizedBox(height: RescueSpace.edge),
        ],
      ],
    );
  }

  Widget _field(RescueLocalizations texts, IncidentField field) =>
      switch (field) {
        IncidentField.type => _choices(
          field,
          value: _details.typeCode,
          choices: {
            for (final type in IncidentType.values)
              type.name: texts.incidentType(type.name),
          },
          onChanged: (type) => _set(_details.copyWith(typeCode: type)),
        ),
        IncidentField.urgency => _choices(
          field,
          value: _details.urgency,
          choices: {
            for (final urgency in IncidentUrgency.values)
              urgency: texts.urgency(urgency.name),
          },
          onChanged: (urgency) => _set(_details.copyWith(urgency: urgency)),
        ),
        IncidentField.mobility => _choices(
          field,
          value: _details.mobility,
          choices: {
            for (final mobility in PersonMobility.values)
              mobility: texts.mobility(mobility.name),
          },
          onChanged: (mobility) => _set(_details.copyWith(mobility: mobility)),
        ),
        IncidentField.place => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(texts.placeHeading),
            if (!widget.isAddition || _before.position == null)
              PositionPart(
                search: _search,
                tools: widget.position,
                canWithhold: false,
              ),
            if (!widget.isAddition || !_before.hasWords) ...[
              const SizedBox(height: RescueSpace.edge),
              LabelledField(
                label: fieldQuestion(texts, field),
                field: TextFormField(
                  initialValue: _details.place.words,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 300,
                  onChanged: (value) => _set(
                    _details.copyWith(place: _details.place.withWords(value)),
                  ),
                ),
              ),
            ],
          ],
        ),
        IncidentField.description => LabelledField(
          label: fieldQuestion(texts, field),
          field: TextFormField(
            initialValue: _details.description,
            minLines: 3,
            maxLines: 5,
            maxLength: 2000,
            onChanged: (value) => _set(_details.copyWith(description: value)),
          ),
        ),
        IncidentField.peopleAffected => _people(texts),
        IncidentField.injuredOrTrapped => _yesOrNo(
          field,
          value: _details.hasInjuredOrTrapped,
          onChanged: (value) =>
              _set(_details.copyWith(hasInjuredOrTrapped: value)),
        ),
        IncidentField.accessibilityNeeds => _yesOrNo(
          field,
          value: _details.hasAccessibilityNeeds,
          onChanged: (value) =>
              _set(_details.copyWith(hasAccessibilityNeeds: value)),
        ),
        IncidentField.immediateHazard => _yesOrNo(
          field,
          value: _details.hasImmediateHazard,
          onChanged: (value) =>
              _set(_details.copyWith(hasImmediateHazard: value)),
        ),
      };

  Widget _people(RescueLocalizations texts) {
    final people = _details.peopleAffected;
    void change(int count) =>
        _set(_details.copyWith(peopleAffected: count, isPeopleMinimum: false));
    return Row(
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
              : () => change(people - 1),
          icon: const Icon(RescueIcons.fewer),
        ),
        IconButton.outlined(
          constraints: const BoxConstraints.tightFor(width: 56, height: 56),
          tooltip: texts.correctionMore,
          onPressed: people == _maxPeople
              ? null
              : () => change((people ?? 0) + 1),
          icon: const Icon(RescueIcons.more),
        ),
      ],
    );
  }

  Widget _yesOrNo(
    IncidentField field, {
    required bool? value,
    required ValueChanged<bool?> onChanged,
  }) => _choices(
    field,
    value: value,
    choices: {true: context.texts.yes, false: context.texts.no},
    onChanged: onChanged,
  );

  /// Nothing is chosen before the person has answered.
  Widget _choices<T>(
    IncidentField field, {
    required T? value,
    required Map<T, String> choices,
    required ValueChanged<T?> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionTitle(fieldQuestion(context.texts, field)),
      RadioGroup<T>(
        groupValue: value,
        onChanged: onChanged,
        child: Column(
          children: [
            for (final MapEntry(key: choice, value: label) in choices.entries)
              RadioListTile<T>(
                contentPadding: EdgeInsets.zero,
                value: choice,
                title: Text(label),
              ),
          ],
        ),
      ),
    ],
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

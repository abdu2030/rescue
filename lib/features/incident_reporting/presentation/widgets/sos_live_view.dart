import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/entities/saved_incident.dart';
import '../../domain/entities/sos_answer.dart';
import '../controllers/sos_controller.dart';
import '../report_texts.dart';
import 'saved_incident_summary.dart';
import 'sos_position.dart';

/// What the person can still do after the questions.
class SosLiveView extends StatefulWidget {
  const SosLiveView({
    super.key,
    required this.incident,
    required this.way,
    required this.controller,
    required this.position,
    required this.callRow,
  });

  final SavedIncident incident;

  /// What is proven about it. Null until that is read.
  final Widget? way;
  final SosController controller;
  final PositionTools position;
  final Widget callRow;

  @override
  State<SosLiveView> createState() => _SosLiveViewState();
}

class _SosLiveViewState extends State<SosLiveView> {
  late final _place = TextEditingController(text: _savedPlace);

  String get _savedPlace => widget.controller.place.words.trim();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context);
    });
  }

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(texts.sosWhere),
        if (widget.controller.search case final search?) ...[
          PositionPart(
            search: search,
            tools: widget.position,
            canWithhold: false,
            told: widget.controller.place.position,
            title: sosPositionTitle(texts, widget.controller),
          ),
          const SizedBox(height: RescueSpace.edge),
        ],
        LabelledField(
          label: texts.placeLabel,
          field: TextField(
            controller: _place,
            minLines: 1,
            maxLines: 4,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: texts.placeExample,
              helperText: texts.sosPlaceHelp,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: RescueSpace.s),
        OutlinedButton.icon(
          onPressed: _canSavePlace ? _savePlace : null,
          icon: const Icon(RescueIcons.place),
          label: Text(
            _canSavePlace || _savedPlace.isEmpty
                ? texts.sosPlaceAdd
                : texts.sosPlaceAdded,
          ),
        ),
        const SizedBox(height: RescueSpace.l),
        widget.callRow,
        const SizedBox(height: RescueSpace.edge),
        SectionTitle(texts.sosSays),
        for (final question in SosQuestion.values)
          ReviewRow(questionText(texts, question), switch (_answerTo(
            question,
          )) {
            final answer? => answerText(texts, answer),
            null => texts.questionSkipped,
          }, questionIcon(question)),
        const SizedBox(height: RescueSpace.m),
        OutlinedButton.icon(
          onPressed: widget.controller.askAgain,
          icon: const Icon(RescueIcons.edit),
          label: Text(texts.questionsAgain),
        ),
        const SizedBox(height: RescueSpace.l),
        SavedIncidentSummary(incident: widget.incident, way: widget.way),
      ],
    );
  }

  bool get _canSavePlace {
    final place = _place.text.trim();
    return place.isNotEmpty && place != _savedPlace;
  }

  void _savePlace() {
    FocusScope.of(context).unfocus();
    widget.controller.describePlace(_place.text.trim());
  }

  SosAnswer? _answerTo(SosQuestion question) => widget.controller.answers
      .where(
        (answer) => switch (question) {
          SosQuestion.whatHappened => answer is WhatHappened,
          SosQuestion.canYouMove => answer is CanYouMove,
          SosQuestion.howManyPeople => answer is HowManyPeople,
          SosQuestion.isDangerNear => answer is IsDangerNear,
        },
      )
      .firstOrNull;
}

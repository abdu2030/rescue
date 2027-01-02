import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/identifiers/short_code.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/incident_change.dart';
import '../controllers/incidents_controller.dart';
import '../incident_texts.dart';
import '../widgets/different_answers.dart';
import 'incident_answer_page.dart';
import 'incident_history_page.dart';
import 'incident_note_page.dart';

/// What members know about one emergency. What they disagree about comes first.
class IncidentPage extends StatefulWidget {
  const IncidentPage({
    super.key,
    required this.controller,
    required this.organisationId,
    required this.incidentId,
    required this.onOpen,
    required this.onUpdates,
    required this.choosePoint,
    required this.onMap,
  });

  final IncidentsController controller;
  final String organisationId;
  final String incidentId;

  /// Opens a page that locks like this one.
  final ValueChanged<Widget> onOpen;

  /// Opens the page that says why something was refused.
  final VoidCallback onUpdates;

  /// Lets somebody choose a point on the map. Null when they chose none.
  final ChoosePoint choosePoint;

  /// Shows this emergency on the map.
  final VoidCallback onMap;

  @override
  State<IncidentPage> createState() => _IncidentPageState();
}

class _IncidentPageState extends State<IncidentPage> {
  IncidentsController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final texts = context.texts;
      final incident = _controller.incident(
        widget.organisationId,
        widget.incidentId,
      );
      return RescueDetailPage(
        title: texts.incidentTitle(shortCodeFor(widget.incidentId)),
        children: [
          if (incident == null)
            InfoBand(
              icon: RescueIcons.hidden,
              tone: RescueTone.info,
              title: texts.incidentGone,
              body: texts.incidentGoneNote,
            )
          else
            ..._parts(context, incident),
        ],
      );
    },
  );

  List<Widget> _parts(BuildContext context, SharedIncident incident) {
    final texts = context.texts;
    final picture = incident.picture;
    final notes = [
      for (final said in picture.changes.reversed)
        if (said.content.note != null) said,
    ];
    return [
      if (_controller.hasRefused(incident)) ...[
        SignRows(
          children: [
            SignRow(
              icon: RescueIcons.problem,
              tone: RescueTone.warning,
              title: texts.incidentRefused,
              details: [texts.incidentRefusedNote],
              onTap: widget.onUpdates,
            ),
          ],
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      if (incident.task case final task?) ...[
        SectionTitle(texts.incidentTask),
        SignRows(
          children: [
            SignRow(
              icon: RescueIcons.task,
              title: task.title,
              details: [task.place],
            ),
          ],
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      for (final question in picture.openQuestions) ...[
        DifferentAnswers(
          controller: _controller,
          incident: incident,
          question: question,
          onAnswer: () => _answer(incident, question),
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      SectionTitle(texts.incidentKnown),
      SignRows(
        children: [
          for (final question in IncidentQuestion.values)
            if (!picture.isOpen(question)) _known(context, incident, question),
        ],
      ),
      if (picture.answersTo(IncidentQuestion.position).isNotEmpty) ...[
        const SizedBox(height: RescueSpace.m),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.onMap,
            icon: const Icon(RescueIcons.map),
            label: Text(texts.mapShow),
          ),
        ),
      ],
      const SizedBox(height: RescueSpace.l),
      SectionTitle(texts.incidentNotes),
      SignRows(
        children: [
          for (final said in notes)
            SaidRow(said, controller: _controller, lines: [said.content.note!]),
          if (notes.isEmpty)
            SignRow(icon: RescueIcons.text, title: texts.incidentNoNotes),
        ],
      ),
      const SizedBox(height: RescueSpace.m),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => widget.onOpen(
            IncidentNotePage(controller: _controller, incident: incident),
          ),
          icon: const Icon(RescueIcons.write),
          label: Text(texts.incidentAddNote),
        ),
      ),
      const SizedBox(height: RescueSpace.l),
      SignRows(
        children: [
          SignRow(
            icon: RescueIcons.reports,
            title: texts.incidentAll,
            details: [texts.incidentAllNote],
            onTap: () => widget.onOpen(
              IncidentHistoryPage(
                controller: _controller,
                organisationId: widget.organisationId,
                incidentId: widget.incidentId,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _known(
    BuildContext context,
    SharedIncident incident,
    IncidentQuestion question,
  ) {
    final texts = context.texts;
    final answer = incident.picture.answersTo(question).firstOrNull;
    return SignRow(
      icon: questionIcon(question, answer?.value),
      tone: questionTone(question, answer?.value),
      title: questionText(texts, question),
      details: [
        answer == null
            ? texts.incidentNobody
            : answerText(context, question, answer.value, _controller.now),
      ],
      state: answer != null && answer.by.every((said) => !said.isConfirmed)
          ? notConfirmed(texts)
          : null,
      note: answer == null
          ? null
          : writersText(
              context,
              answer,
              me: _controller.accountId,
              now: _controller.now,
            ),
      onTap: () => _answer(incident, question),
    );
  }

  /// The page shows what was known when it opened, and only that counts as seen.
  void _answer(SharedIncident incident, IncidentQuestion question) =>
      widget.onOpen(
        IncidentAnswerPage(
          controller: _controller,
          incident: incident,
          question: question,
          choosePoint: widget.choosePoint,
        ),
      );
}

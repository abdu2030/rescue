import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/fact_strip.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/report_path.dart';
import '../controllers/reports_controller.dart';
import '../delivery_texts.dart';
import '../widgets/failure_dialog.dart';
import '../widgets/report_path_line.dart';
import 'correction_page.dart';

/// One SOS or report: what is proven, what it says, and how to change it.
class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.controller,
    required this.incidentId,
    required this.clock,
  });

  final ReportsController controller;
  final String incidentId;
  final DateTime Function() clock;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  bool _isCancelling = false;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final incident = widget.controller.incident(widget.incidentId);
        return RescueDetailPage(
          title: incident == null
              ? texts.reportPageTitle
              : incidentTitle(texts, incident),
          children: incident == null
              ? [Text(texts.reportGone)]
              : _content(incident, widget.clock()),
        );
      },
    );
  }

  List<Widget> _content(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    final state = incident.stateAt(now);
    final events = reportEventsOf(incident, now);
    return [
      Semantics(
        liveRegion: true,
        child: InfoBand(
          icon: stateIcon(state),
          title: currentStateText(texts, incident, now),
          body: _note(incident, state, now),
          tone: stateTone(state),
        ),
      ),
      const SizedBox(height: 16),
      SectionTitle(texts.reportWhere),
      ReportPathLine(incident: incident, now: now),
      const SizedBox(height: 16),
      FactStrip([
        Fact.code(incident.shortCode, texts.factCode),
        if (incident.details.peopleAffected case final people?)
          Fact(
            incident.details.isPeopleMinimum
                ? texts.peopleOrMore(people)
                : '$people',
            texts.factPeople,
          ),
      ]),
      const SizedBox(height: 16),
      if (events.isNotEmpty) ...[
        SectionTitle(texts.reportHistory),
        ReportEventRows(incident: incident, events: events, now: now),
        const SizedBox(height: 16),
      ],
      SectionTitle(texts.reportContent),
      if (incident.isExercise)
        InfoBand(
          icon: RescueIcons.practice,
          title: texts.practiceTitle,
          body: texts.practiceNote,
          tone: RescueTone.exercise,
        ),
      ..._details(incident),
      if (incident.canBeChanged(now)) ...[
        const SizedBox(height: 24),
        ..._actions(incident, now),
      ],
    ];
  }

  String _note(TrackedIncident incident, ReceiptState state, DateTime now) {
    final texts = context.texts;
    if (state == ReceiptState.cancelled) {
      final cancellation = incident.cancellation!;
      return switch (cancellation.stateAt(now)) {
        ReceiptState.queued => texts.reportCancellationWaits,
        final way => texts.cancellationState(
          stateText(texts, way, phoneCount: cancellation.carrierCount),
        ),
      };
    }
    if (state == ReceiptState.rejected) {
      for (final receipt in incident.updates.first.receipts) {
        if (receipt.reason case final reason?) {
          return refusalText(texts, reason);
        }
      }
    }
    return [
      stateNote(texts, state),
      if (incident.isCorrectionBehind(now)) texts.reportCorrectionBehind,
    ].join(' ');
  }

  List<Widget> _details(TrackedIncident incident) {
    final texts = context.texts;
    final details = incident.details;
    String yesOrNo(bool value) => value ? texts.yes : texts.no;
    return [
      if (details.typeCode case final type? when incident.isSos)
        ReviewRow(
          texts.reportKind,
          texts.incidentType(type),
          RescueIcons.forIncident(type),
        ),
      if (details.mobility case final mobility?)
        ReviewRow(
          texts.questionMove,
          texts.mobility(mobility.name),
          RescueIcons.canMove,
        ),
      ReviewRow(
        texts.place,
        details.place.isEmpty ? texts.placeUnknown : details.place,
        RescueIcons.place,
      ),
      if (details.description.isNotEmpty || !incident.isSos)
        ReviewRow(
          texts.reportDescription,
          details.description.isEmpty
              ? texts.reportNotDescribed
              : details.description,
          RescueIcons.text,
        ),
      if (details.hasInjuredOrTrapped case final value?)
        ReviewRow(texts.injuredOrTrapped, yesOrNo(value), RescueIcons.injured),
      if (details.hasAccessibilityNeeds case final value?)
        ReviewRow(
          texts.accessibilityNeeds,
          yesOrNo(value),
          RescueIcons.accessibility,
        ),
      if (details.hasImmediateHazard case final value?)
        ReviewRow(texts.immediateHazard, yesOrNo(value), RescueIcons.hazard),
    ];
  }

  List<Widget> _actions(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    final isActiveSos = incident.isActiveSos(now);
    final onCorrect = _isCancelling ? null : () => _correct(incident);
    const edit = Icon(RescueIcons.edit);
    final correct = Text(
      incident.isSos ? texts.reportCorrectSos : texts.reportCorrect,
    );
    return [
      if (isActiveSos) ...[
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _isCancelling
                ? null
                : () => _change(() => _endIfSafe(incident)),
            icon: const Icon(RescueIcons.done),
            label: Text(texts.cancelSafe),
          ),
        ),
        const SizedBox(height: 12),
      ],
      SizedBox(
        width: double.infinity,
        child: isActiveSos
            ? OutlinedButton.icon(
                onPressed: onCorrect,
                icon: edit,
                label: correct,
              )
            : FilledButton.icon(
                onPressed: onCorrect,
                icon: edit,
                label: correct,
              ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _isCancelling
              ? null
              : () => _change(() => _removeOrCancel(incident)),
          icon: const Icon(RescueIcons.close),
          label: Text(
            incident.isSos ? texts.reportCancelSos : texts.reportCancel,
          ),
        ),
      ),
    ];
  }

  void _correct(TrackedIncident incident) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CorrectionPage(
          incident: incident,
          onSave: (corrected) => widget.controller.correct(incident, corrected),
        ),
      ),
    );
  }

  /// [change] returns true when the report was deleted from this phone.
  Future<void> _change(Future<bool> Function() change) async {
    final texts = context.texts;
    setState(() => _isCancelling = true);
    var isRemoved = false;
    var hasFailed = false;
    try {
      isRemoved = await change();
    } on Object {
      hasFailed = true;
    }
    if (!mounted) return;
    setState(() => _isCancelling = false);
    if (hasFailed) {
      await showFailure(
        context,
        title: texts.reportNotCancelled,
        message: texts.reportNotCancelledNote,
      );
    } else if (isRemoved) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(texts.reportRemoved)));
      Navigator.of(context).pop();
    }
  }

  Future<bool> _endIfSafe(TrackedIncident incident) async {
    final texts = context.texts;
    final isSafe = await askToChoose(
      context,
      title: texts.safeQuestion,
      note: texts.safeQuestionNote,
      choices: {true: texts.safeYes},
      keepLabel: texts.safeKeep,
    );
    if (isSafe ?? false) {
      await widget.controller.cancel(
        incident.incidentId,
        CancellationReason.noLongerNeeded,
      );
    }
    return false;
  }

  Future<bool> _removeOrCancel(TrackedIncident incident) async {
    if (incident.canBeRemoved) {
      if (await _confirmRemoval(incident) != true) return false;
      if (await widget.controller.remove(incident.incidentId)) return true;
      // It was handed to another phone while the question was open.
      if (!mounted) return false;
    }
    final reason = await _askReason(incident);
    if (reason != null) {
      await widget.controller.cancel(incident.incidentId, reason);
    }
    return false;
  }

  Future<bool?> _confirmRemoval(TrackedIncident incident) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        incident.isSos
            ? context.texts.reportDeleteSosQuestion
            : context.texts.reportDeleteQuestion,
      ),
      content: Text(
        incident.isSos
            ? context.texts.reportDeleteSosNote
            : context.texts.reportDeleteNote,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.texts.reportKeep),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.texts.reportDelete),
        ),
      ],
    ),
  );

  Future<CancellationReason?> _askReason(TrackedIncident incident) =>
      askToChoose(
        context,
        title: context.texts.reportCancelReason,
        note: context.texts.reportCancelReasonNote,
        choices: {
          for (final reason in CancellationReason.values)
            reason: cancellationText(
              context.texts,
              reason,
              isSos: incident.isSos,
            ),
        },
        keepLabel: context.texts.reportDoNotCancel,
      );
}

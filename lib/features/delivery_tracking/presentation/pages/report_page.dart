import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/byte_size.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';
import '../../../../core/protocol/sender_quota.dart';
import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/side_by_side.dart';
import '../../../../design_system/components/tone_sign.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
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
        if (incident == null) {
          return RescueDetailPage(
            title: texts.reportPageTitle,
            children: [Text(texts.reportGone)],
          );
        }
        final letters = incident.shortCode.replaceAll('-', '').split('');
        return AgeBuilder(
          builder: (_) => RescueDetailPage(
            title: texts.reportCode(incident.shortCode),
            titleSemantics: texts.reportCode(letters.join(' ')),
            children: _content(incident, widget.clock()),
          ),
        );
      },
    );
  }

  List<Widget> _content(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    final state = incident.stateAt(now);
    final events = reportEventsOf(incident, now);
    final canBeChanged = incident.canBeChanged(now);
    return [
      _head(incident, now),
      const SizedBox(height: RescueSpace.edge),
      InfoBand(
        icon: stateIcon(state),
        title: currentStateText(texts, incident, now),
        body: _note(incident, state, now),
        tone: stateTone(state),
        isLive: true,
      ),
      const SizedBox(height: RescueSpace.edge),
      SectionTitle(incident.isSos ? texts.reportWhereSos : texts.reportWhere),
      ReportPathLine(incident: incident, now: now),
      const SizedBox(height: RescueSpace.edge),
      if (canBeChanged) ...[
        ..._changes(incident, now),
        const SizedBox(height: RescueSpace.l),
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
      const SizedBox(height: RescueSpace.l),
      if (incident.files.isNotEmpty) ...[
        SectionTitle(texts.evidenceHeading),
        ..._files(incident, now),
        const SizedBox(height: RescueSpace.l),
      ],
      if (events.isNotEmpty) ...[
        SectionTitle(texts.reportHistory),
        ReportEventRows(incident: incident, events: events, now: now),
        const SizedBox(height: RescueSpace.l),
      ],
      if (canBeChanged)
        _wide(
          OutlinedButton.icon(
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

  /// What it is about, in a glance.
  Widget _head(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    final details = incident.details;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          ToneSign(
            icon: incidentIcon(incident),
            tone: incidentTone(incident, now),
            extent: ToneSign.largeSize,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeading(incidentTitle(texts, incident)),
                if (details.place.isNotEmpty) Text(details.place),
                if (details.peopleAffected case final people?)
                  Text(
                    details.isPeopleMinimum
                        ? texts.peopleNeedHelpOrMore(people)
                        : texts.peopleNeedHelp(people),
                  ),
                Text(timeText(context, incident.savedAt, now)),
              ],
            ),
          ),
        ],
      ),
    );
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
    final travel = ReportTravel.of(context);
    return [
      stateNote(texts, state, travel),
      if (incident.waitsUntil case final time?
          when time.isAfter(now) &&
              state == ReceiptState.queued &&
              travel.works)
        texts.reportWaitsTurn(
          SenderQuota.reportsPerDay,
          clockText(context, time, now),
        ),
      if (incident.isCorrectionBehind(now)) texts.reportCorrectionBehind,
    ].join(' ');
  }

  List<Widget> _details(TrackedIncident incident) {
    final texts = context.texts;
    final unsaid = incident.unsaidFields;
    return [
      for (final field in incident.saidFields)
        ReviewRow(
          fieldQuestion(texts, field),
          fieldAnswer(texts, incident.details, field),
          fieldIcon(incident.details, field),
          tone: field == IncidentField.type
              ? RescueTone.forIncident(incident.details.typeCode)
              : RescueTone.info,
        ),
      if (unsaid.isNotEmpty)
        ReviewRow(
          texts.reportUnsaid,
          [for (final field in unsaid) fieldText(texts, field)].join(', '),
          RescueIcons.unknown,
        ),
    ];
  }

  /// Each one has its own way, so a report can be further than its photos.
  List<Widget> _files(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    final files = [
      for (final file in incident.files)
        (file: file, state: incident.fileStateAt(file, now)),
    ];
    return [
      for (final (:file, :state) in files)
        ReviewRow(
          texts.evidenceSummary(
            texts.evidenceKind(file.kind),
            formatByteSize(file.bytes),
          ),
          stateText(texts, state, phoneCount: file.way?.carrierCount ?? 0),
          RescueIcons.forFile(file.kind),
        ),
      if (ReportTravel.of(context).works &&
          files.any(
            (row) =>
                row.state == ReceiptState.queued ||
                row.state == ReceiptState.relayed,
          )) ...[
        const SizedBox(height: RescueSpace.s),
        Text(texts.reportFilesNote),
      ],
    ];
  }

  List<Widget> _changes(TrackedIncident incident, DateTime now) {
    final texts = context.texts;
    return [
      if (incident.isActiveSos(now)) ...[
        _wide(
          FilledButton.icon(
            onPressed: _isCancelling
                ? null
                : () => _change(() => _endIfSafe(incident)),
            icon: const Icon(RescueIcons.done),
            label: Text(texts.cancelSafe),
          ),
        ),
        const SizedBox(height: RescueSpace.s),
      ],
      SideBySide(
        words: [texts.reportAdd, texts.reportCorrect],
        children: [
          OutlinedButton(
            onPressed: _isCancelling
                ? null
                : () => _correct(incident, isAddition: true),
            child: Text(texts.reportAdd, textAlign: TextAlign.center),
          ),
          if (incident.saidFields.isNotEmpty)
            OutlinedButton(
              onPressed: _isCancelling
                  ? null
                  : () => _correct(incident, isAddition: false),
              child: Text(texts.reportCorrect, textAlign: TextAlign.center),
            ),
        ],
      ),
    ];
  }

  Widget _wide(Widget button) =>
      SizedBox(width: double.infinity, child: button);

  void _correct(TrackedIncident incident, {required bool isAddition}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CorrectionPage(
          incident: incident,
          isAddition: isAddition,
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

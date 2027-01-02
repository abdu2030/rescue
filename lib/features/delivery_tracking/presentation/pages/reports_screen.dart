import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../../position/position.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/incident_tracking.dart';
import '../controllers/reports_controller.dart';
import '../delivery_texts.dart';
import 'report_page.dart';

/// Every SOS and report written on this phone, with what is proven about it.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.openTracking,
    required this.onContinueReport,
    required this.position,
    this.clock = DateTime.now,
  });

  final Future<IncidentTracking> Function() openTracking;

  /// Gets the id of the unfinished report.
  final ValueChanged<String> onContinueReport;
  final PositionTools position;
  final DateTime Function() clock;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late final ReportsController _controller = ReportsController(
    openTracking: widget.openTracking,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => AgeBuilder(
        builder: (context) {
          final reports = _controller.reports;
          return RescuePageScaffold(
            children: [
              if (_controller.hasFailed) ..._failure(),
              if (reports != null)
                ..._reports(reports)
              else if (!_controller.hasFailed)
                LinearProgressIndicator(semanticsLabel: texts.reportsLoading),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _failure() => [
    InfoBand(
      icon: RescueIcons.warning,
      title: context.texts.reportsUnreadable,
      body: context.texts.reportsUnreadableNote,
      tone: RescueTone.warning,
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      onPressed: _controller.load,
      icon: const Icon(RescueIcons.retry),
      label: Text(context.texts.tryAgain),
    ),
    const SizedBox(height: 16),
  ];

  List<Widget> _reports(TrackedReports reports) {
    final texts = context.texts;
    final now = widget.clock();
    final incidents = reports.incidents;
    final onlyHere = incidents
        .where((incident) => incident.stateAt(now) == ReceiptState.queued)
        .length;
    return [
      if (reports.damagedAt case final damagedAt?) ...[
        InfoBand(
          icon: RescueIcons.warning,
          title: texts.reportsMissing,
          body: texts.reportsMissingNote(timeText(context, damagedAt, now)),
          tone: RescueTone.warning,
        ),
        const SizedBox(height: RescueSpace.edge),
      ],
      if (onlyHere > 0)
        InfoBand(
          icon: stateIcon(ReceiptState.queued),
          title: texts.reportsOnlyHere(onlyHere),
          body: switch (ReportTravel.of(context)) {
            ReportTravel.staysHere => texts.reportsOnlyHereNote,
            ReportTravel.nearbyInPractice => texts.travelOnlyHereNote,
            _ => texts.onlineOnlyHereNote,
          },
          tone: RescueTone.warning,
        ),
      if (incidents.isEmpty && reports.unfinished.isEmpty)
        Text(texts.reportsNone)
      // The line of the message above is enough.
      else if (onlyHere > 0)
        Column(children: _rows(reports, now))
      else
        SignRows(children: _rows(reports, now)),
    ];
  }

  List<Widget> _rows(TrackedReports reports, DateTime now) {
    final texts = context.texts;
    return [
      for (final unfinished in reports.unfinished)
        SignRow(
          title: texts.reportsUnfinished,
          details: [
            if (unfinished.typeCode case final type?) texts.incidentType(type),
          ],
          state: signState(
            ReceiptState.draft,
            stateText(texts, ReceiptState.draft),
          ),
          note: texts.reportsChangedAt(
            timeText(context, unfinished.changedAt, now),
          ),
          icon: unfinished.typeCode == null
              ? stateIcon(ReceiptState.draft)
              : RescueIcons.forIncident(unfinished.typeCode),
          tone: RescueTone.forIncident(unfinished.typeCode),
          onTap: () => widget.onContinueReport(unfinished.draftId),
        ),
      for (final incident in reports.incidents)
        SignRow(
          title: incidentTitle(texts, incident),
          code: incident.shortCode,
          state: signState(
            incident.stateAt(now),
            currentStateText(texts, incident, now),
          ),
          note: texts.reportsSavedAt(timeText(context, incident.savedAt, now)),
          icon: incidentIcon(incident),
          tone: incidentTone(incident, now),
          onTap: () => _open(incident),
        ),
    ];
  }

  void _open(TrackedIncident incident) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportPage(
          controller: _controller,
          incidentId: incident.incidentId,
          position: widget.position,
          clock: widget.clock,
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/report_tile.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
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
    this.clock = DateTime.now,
  });

  final Future<IncidentTracking> Function() openTracking;
  final VoidCallback onContinueReport;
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
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final reports = _controller.reports;
        return RescuePageScaffold(
          children: [
            if (_controller.hasFailed) ..._failure(),
            if (reports != null)
              ..._reports(reports)
            else if (!_controller.hasFailed)
              const LinearProgressIndicator(semanticsLabel: 'Loading reports'),
          ],
        );
      },
    );
  }

  List<Widget> _failure() => [
    const InfoBand(
      icon: RescueIcons.warning,
      title: 'Your reports cannot be read right now',
      body: 'What you saved is still on this phone.',
      tone: RescueTone.warning,
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      onPressed: _controller.load,
      icon: const Icon(RescueIcons.retry),
      label: const Text('Try again'),
    ),
    const SizedBox(height: 16),
  ];

  List<Widget> _reports(TrackedReports reports) {
    final now = widget.clock();
    final incidents = reports.incidents;
    final onlyHere = incidents
        .where((incident) => incident.stateAt(now) == ReceiptState.queued)
        .length;
    return [
      if (reports.damagedAt case final damagedAt?) ...[
        InfoBand(
          icon: RescueIcons.warning,
          title: 'Older reports may be missing',
          body:
              'The storage of this phone was damaged. Everything that could still be read is listed here. If a report is missing and you still need help, save it again. Found: ${timeText(context, damagedAt, now)}.',
          tone: RescueTone.warning,
        ),
        const SizedBox(height: RescueSpace.edge),
      ],
      if (onlyHere > 0)
        StatusStrip(
          icon: stateIcon(ReceiptState.queued),
          label: onlyHere == 1
              ? '1 report is only on this phone'
              : '$onlyHere reports are only on this phone',
          message:
              'This version cannot pass reports on yet, so call an official emergency number if you can.',
          tone: RescueTone.warning,
        ),
      if (reports.unfinished case final unfinished?)
        ReportTile(
          title: 'Unfinished report',
          status: stateText(ReceiptState.draft),
          time: 'Changed: ${timeText(context, unfinished.changedAt, now)}',
          icon: stateIcon(ReceiptState.draft),
          tone: stateTone(ReceiptState.draft),
          onTap: widget.onContinueReport,
        ),
      for (final incident in incidents)
        ReportTile(
          title: '${incidentTitle(incident)}  ${incident.shortCode}',
          status: currentStateText(incident, now),
          time: 'Saved: ${timeText(context, incident.savedAt, now)}',
          icon: incidentIcon(incident),
          tone: stateTone(incident.stateAt(now)),
          onTap: () => _open(incident),
        ),
      if (incidents.isEmpty && reports.unfinished == null)
        const Text('SOS and reports that you save appear here.'),
    ];
  }

  void _open(TrackedIncident incident) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportPage(
          controller: _controller,
          incidentId: incident.incidentId,
          clock: widget.clock,
        ),
      ),
    );
  }
}

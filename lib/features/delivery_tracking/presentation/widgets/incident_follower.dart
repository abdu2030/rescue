import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/incident_tracking.dart';
import '../controllers/reports_controller.dart';
import '../delivery_texts.dart';
import 'report_path_line.dart';
import 'state_band.dart';

/// Tells the page that has just saved an SOS or report how far it comes.
class IncidentFollower extends StatefulWidget {
  const IncidentFollower({
    super.key,
    required this.openTracking,
    required this.incidentId,
    required this.build,
    this.clock = DateTime.now,
  });

  final Future<IncidentTracking> Function() openTracking;

  /// Null until it is saved. Nothing is read before that, because saving an SOS
  /// comes first.
  final String? incidentId;

  /// Gets null while nothing was read. `proven` is null until somebody has
  /// confirmed something.
  final Widget Function(({String? proven, Widget way})? way) build;
  final DateTime Function() clock;

  @override
  State<IncidentFollower> createState() => _IncidentFollowerState();
}

class _IncidentFollowerState extends State<IncidentFollower> {
  late final _reports = ReportsController(openTracking: widget.openTracking);

  @override
  void initState() {
    super.initState();
    if (widget.incidentId != null) unawaited(_reports.load());
  }

  @override
  void didUpdateWidget(IncidentFollower old) {
    super.didUpdateWidget(old);
    final id = widget.incidentId;
    if (id != null && id != old.incidentId) unawaited(_reports.load());
  }

  @override
  void dispose() {
    _reports.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reports,
    builder: (context, _) => AgeBuilder(
      builder: (context) => widget.build(switch (widget.incidentId) {
        final id? => _wayOf(_reports.incident(id), widget.clock()),
        null => null,
      }),
    ),
  );

  ({String? proven, Widget way})? _wayOf(
    TrackedIncident? incident,
    DateTime now,
  ) {
    if (incident == null) return null;
    return (
      proven: switch (incident.stateAt(now)) {
        ReceiptState.queued || ReceiptState.failed => null,
        _ => currentStateText(context.texts, incident, now),
      },
      way: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.edge,
        children: [
          StateBand(incident: incident, now: now),
          ReportPathLine(incident: incident, now: now),
        ],
      ),
    );
  }
}

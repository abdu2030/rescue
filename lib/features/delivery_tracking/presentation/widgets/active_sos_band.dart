import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/sos_band.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/incident_tracking.dart';
import '../controllers/reports_controller.dart';
import '../delivery_texts.dart';
import '../pages/report_page.dart';

/// Stays until the last SOS of this phone was ended. A tap shows it.
class ActiveSosBand extends StatefulWidget {
  const ActiveSosBand({
    super.key,
    required this.openTracking,
    required this.phone,
    required this.position,
    this.clock = DateTime.now,
  });

  final Future<IncidentTracking> Function() openTracking;

  /// Announces from time to time that the phone was checked.
  final Listenable phone;
  final PositionTools position;
  final DateTime Function() clock;

  @override
  State<ActiveSosBand> createState() => _ActiveSosBandState();
}

class _ActiveSosBandState extends State<ActiveSosBand> {
  late final _reports = ReportsController(openTracking: widget.openTracking);

  @override
  void initState() {
    super.initState();
    widget.phone.addListener(_onPhone);
    unawaited(_reports.load());
  }

  @override
  void dispose() {
    widget.phone.removeListener(_onPhone);
    _reports.dispose();
    super.dispose();
  }

  void _onPhone() {
    // The storage may work again. Changes in it are announced by themselves.
    if (_reports.hasFailed) unawaited(_reports.load());
    // An SOS gets too old without a change.
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _reports,
    builder: (context, _) {
      final now = widget.clock();
      final sos = _reports.activeSos(now);
      if (sos == null) return const SizedBox(width: double.infinity);
      return SosBand(
        title: context.texts.sosActive,
        note: currentStateText(context.texts, sos, now),
        onTap: () => _open(sos),
      );
    },
  );

  void _open(TrackedIncident sos) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportPage(
          controller: _reports,
          incidentId: sos.incidentId,
          position: widget.position,
          clock: widget.clock,
        ),
      ),
    );
  }
}

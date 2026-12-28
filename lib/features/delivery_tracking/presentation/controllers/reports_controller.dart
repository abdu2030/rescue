import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../domain/entities/tracked_incident.dart';
import '../../domain/incident_tracking.dart';

/// Keeps the reports of this phone up to date for the list and report pages.
class ReportsController extends ChangeNotifier {
  ReportsController({required Future<IncidentTracking> Function() openTracking})
    : _openTracking = openTracking;

  final Future<IncidentTracking> Function() _openTracking;

  IncidentTracking? _tracking;
  StreamSubscription<void>? _changes;
  TrackedReports? _reports;
  bool _hasFailed = false;
  Future<void>? _loading;
  bool _isStale = false;
  bool _isDisposed = false;

  /// Null until the first load is complete.
  TrackedReports? get reports => _reports;

  /// True when the reports could not be read.
  bool get hasFailed => _hasFailed;

  /// The newest SOS that nobody ended.
  TrackedIncident? activeSos(DateTime now) => _reports?.incidents
      .where((incident) => incident.isActiveSos(now))
      .firstOrNull;

  TrackedIncident? incident(String incidentId) {
    for (final incident in _reports?.incidents ?? const <TrackedIncident>[]) {
      if (incident.incidentId == incidentId) return incident;
    }
    return null;
  }

  /// Reads everything again. Changes that arrive meanwhile lead to one more
  /// read at the end.
  Future<void> load() {
    _isStale = true;
    return _loading ??= _loadUntilFresh();
  }

  /// Throws if the correction could not be stored.
  Future<void> correct(
    TrackedIncident incident,
    IncidentDetails corrected,
  ) async {
    await _tracking!.correct(incident, corrected);
    await load();
  }

  /// Returns false when another phone may already have the report.
  Future<bool> remove(String incidentId) async {
    final isRemoved = await _tracking!.remove(incidentId);
    await load();
    return isRemoved;
  }

  /// Throws if the cancellation could not be stored.
  Future<void> cancel(String incidentId, CancellationReason reason) async {
    await _tracking!.cancel(incidentId, reason);
    await load();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _loadUntilFresh() async {
    while (_isStale && !_isDisposed) {
      _isStale = false;
      try {
        final tracking = _tracking ??= await _openTracking();
        if (_isDisposed) return;
        _changes ??= tracking.changes.listen((_) => unawaited(load()));
        _reports = await tracking.load();
        _hasFailed = false;
      } on Object {
        // Old entries stay visible, but the screen says that they may be old.
        _hasFailed = true;
      }
      if (!_isDisposed) notifyListeners();
    }
    // In the same step as the last check, so that no change is missed.
    _loading = null;
  }
}

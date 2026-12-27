import '../../../core/protocol/incident_payload.dart';
import 'entities/tracked_incident.dart';

typedef TrackedReports = ({
  /// The last changed first.
  List<UnfinishedReport> unfinished,

  /// Newest first.
  List<TrackedIncident> incidents,

  /// When the storage of this phone was found damaged. Older reports may be
  /// missing then.
  DateTime? damagedAt,
});

/// The SOS and reports written on this phone, and what is proven about them.
abstract interface class IncidentTracking {
  Future<TrackedReports> load();

  /// Fires after something changed that [load] returns.
  Stream<void> get changes;

  /// Saves a signed correction with the changed details. Throws if it could not
  /// be stored.
  Future<void> correct(TrackedIncident incident, IncidentDetails corrected);

  /// Deletes the report and its evidence from this phone. Returns false, and
  /// changes nothing, when another phone may already have it.
  Future<bool> remove(String incidentId);

  /// Saves a signed cancellation. Throws if it could not be stored.
  Future<void> cancel(String incidentId, CancellationReason reason);
}

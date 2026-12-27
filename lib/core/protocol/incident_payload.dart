import 'message_envelope.dart';

/// How long a report may travel before phones stop passing it on.
const incidentLifetime = Duration(hours: 72);

/// What happened. The names are the codes in a report.
enum IncidentType {
  medical,
  fire,
  flood,
  buildingCollapse,
  violence,
  missingOrTrapped,
  road,
  powerOrGas,
  other,
}

/// How fast help is needed. The names are the codes in a report.
enum IncidentUrgency {
  lifeThreatening(MessagePriority.critical),
  high(MessagePriority.urgent),
  soon(MessagePriority.normal),
  information(MessagePriority.low);

  const IncidentUrgency(this.priority);

  final MessagePriority priority;
}

/// Whether the person who needs help can move. The names are the codes in an SOS.
enum PersonMobility { canMove, canMoveHurt, cannotMoveHurt, trapped }

/// Who may see a report. The names are the codes in a report.
enum IncidentVisibility { authorisedResponders, relayDevices, publicIfApproved }

/// Why the sender withdrew an incident that other phones may already have.
enum CancellationReason { mistake, noLongerNeeded, duplicate }

/// The place in the person's own words. The phone never fills in a position that
/// it did not measure.
Map<String, Object?> describedLocation(String place) {
  final words = place.trim();
  return words.isEmpty
      ? const {'source': 'unknown'}
      : {'source': 'reporterDescription', 'description': words};
}

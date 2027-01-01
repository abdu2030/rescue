import '../../../core/protocol/incident_payload.dart';
import '../domain/public_alert.dart';

/// Invented alerts for development, to see all kinds without a server.
List<PublicAlert> exampleAlerts(DateTime now) => [
  PublicAlert(
    kind: IncidentType.flood,
    title: 'Flood warning',
    area: 'Bole and Kazanchis',
    source: AlertSource.authority,
    sender: 'An invented office',
    isSignatureChecked: false,
    urgency: AlertUrgency.immediate,
    severity: AlertSeverity.severe,
    certainty: AlertCertainty.observed,
    steps: const [
      'Move to higher ground.',
      'Stay off bridges and low crossings.',
      'Help neighbours who cannot walk.',
    ],
    issuedAt: now.subtract(const Duration(minutes: 22)),
    endsAt: now.add(const Duration(hours: 4)),
    isExample: true,
  ),
  PublicAlert(
    kind: IncidentType.road,
    title: 'Road closed',
    area: 'Meskel Square, westbound',
    source: AlertSource.organisation,
    sender: 'An invented organisation',
    isSignatureChecked: false,
    urgency: AlertUrgency.immediate,
    severity: AlertSeverity.minor,
    certainty: AlertCertainty.observed,
    steps: const ['Use another road.'],
    issuedAt: now.subtract(const Duration(hours: 5)),
    endsAt: now.add(const Duration(hours: 2)),
    replacedAt: now.subtract(const Duration(minutes: 40)),
    isExample: true,
  ),
];

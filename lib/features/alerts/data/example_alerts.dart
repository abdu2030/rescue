import '../../../core/protocol/incident_payload.dart';
import '../domain/public_alert.dart';

/// Invented alerts for development, until phones can receive real ones.
List<PublicAlert> exampleAlerts(DateTime now) => [
  PublicAlert(
    kind: IncidentType.flood,
    title: 'Flood warning',
    area: 'Bole and Kazanchis',
    source: AlertSource.authority,
    sender: 'An invented office',
    isSignatureChecked: false,
    isDangerToLife: true,
    certainty: 'Now, seen by teams',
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
    isDangerToLife: false,
    certainty: 'Since this morning',
    steps: const ['Use another road.'],
    issuedAt: now.subtract(const Duration(hours: 5)),
    endsAt: now.add(const Duration(hours: 2)),
    replacedAt: now.subtract(const Duration(minutes: 40)),
    isExample: true,
  ),
];

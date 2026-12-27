import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/alerts/alerts.dart';

/// Official and checked, unless a test says something else. Until 18:00.
PublicAlert floodAlert(
  DateTime now, {
  String title = 'Flood warning',
  AlertSource source = AlertSource.authority,
  bool isSignatureChecked = true,
  bool isExample = false,
  DateTime? endsAt,
  DateTime? replacedAt,
}) => PublicAlert(
  kind: IncidentType.flood,
  title: title,
  area: 'Bole and Kazanchis',
  source: source,
  sender: 'City emergency coordination',
  isSignatureChecked: isSignatureChecked,
  isDangerToLife: true,
  certainty: 'Now, seen by teams',
  steps: const [
    'Move to higher ground.',
    'Stay off bridges and low crossings.',
    'Help neighbours who cannot walk.',
  ],
  issuedAt: now.subtract(const Duration(minutes: 22)),
  endsAt: endsAt ?? DateTime(now.year, now.month, now.day, 18),
  replacedAt: replacedAt,
  isExample: isExample,
);

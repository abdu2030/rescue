import 'dart:convert';

import 'package:drift/drift.dart';

import '../protocol/message_envelope.dart';
import 'local_database.dart';

/// An incident that is safe on this phone, but not signed and queued yet.
typedef UnsignedIncident = ({
  String incidentId,
  String payloadType,
  MessagePriority priority,
  Map<String, Object?> details,
  bool isExercise,
  Duration holdFor,
  DateTime savedAt,
});

/// Signing can take seconds on a slow phone, and the app may be closed
/// meanwhile. So an SOS is stored here first.
class UnsignedIncidents {
  const UnsignedIncidents(this._database);

  final RescueMeshDatabase _database;

  Future<void> add(UnsignedIncident incident) => _database.customStatement(
    '''
      INSERT INTO unsigned_incidents (
        incident_id, payload_type, priority, details_json, is_exercise,
        hold_seconds, saved_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      incident.incidentId,
      incident.payloadType,
      incident.priority.name,
      jsonEncode(incident.details),
      incident.isExercise ? 1 : 0,
      incident.holdFor.inSeconds,
      incident.savedAt.toUtc().toIso8601String(),
    ],
  );

  /// Oldest first.
  Future<List<UnsignedIncident>> all() async {
    final rows = await _database
        .customSelect('SELECT * FROM unsigned_incidents ORDER BY saved_at')
        .get();
    return [
      for (final row in rows)
        (
          incidentId: row.read<String>('incident_id'),
          payloadType: row.read<String>('payload_type'),
          priority: MessagePriority.values.byName(row.read<String>('priority')),
          details:
              jsonDecode(row.read<String>('details_json'))
                  as Map<String, Object?>,
          isExercise: row.read<int>('is_exercise') == 1,
          holdFor: Duration(seconds: row.read<int>('hold_seconds')),
          savedAt: DateTime.parse(row.read<String>('saved_at')),
        ),
    ];
  }

  /// Returns false when it was removed before.
  Future<bool> remove(String incidentId) async {
    final removed = await _database.customUpdate(
      'DELETE FROM unsigned_incidents WHERE incident_id = ?',
      variables: [Variable.withString(incidentId)],
    );
    return removed == 1;
  }
}

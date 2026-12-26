import '../../../core/persistence/incident_outbox.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/entities/saved_incident.dart';
import '../domain/incident_reporting_services.dart';
import 'incident_payloads.dart';

/// Stores an SOS in the encrypted database before anything else happens.
class EncryptedSosOutbox implements SosOutbox {
  const EncryptedSosOutbox(this._outbox, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final IncidentOutbox _outbox;
  final DateTime Function() _clock;

  @override
  Future<SavedIncident> save({required String languageCode}) async {
    final queued = await _outbox.queue(
      payloadType: PayloadType.sosCreated,
      priority: MessagePriority.critical,
      details: sosDetails(capturedAt: _clock(), languageCode: languageCode),
      holdFor: sosCancelWindow,
    );
    return savedIncident(queued, isExercise: _outbox.isExercise);
  }

  @override
  Future<SosCancellation> cancel(String incidentId) async {
    if (await _outbox.withdraw(incidentId)) return SosCancellation.removed;
    await _outbox.cancel(incidentId, reason: CancellationReason.mistake);
    return SosCancellation.signed;
  }

  @override
  Future<bool> passOnNow(String incidentId) => _outbox.release(incidentId);
}

SavedIncident savedIncident(
  QueuedIncident queued, {
  required bool isExercise,
}) => SavedIncident(
  incidentId: queued.incidentId,
  savedAt: queued.savedAt,
  passOnFrom: queued.passOnFrom,
  isExercise: isExercise,
);

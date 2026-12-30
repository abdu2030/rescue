import '../security/envelope_signing.dart';
import 'audit_log.dart';
import 'evidence_store.dart';
import 'repositories.dart';

/// Deletes evidence that nobody needs any more.
///
/// Only a report that was cancelled or refused gives up its evidence. A report
/// that waits, or that expired without reaching anyone, keeps it: this phone may
/// have the only copy. A receipt for a report does not cover its files either, and
/// the receipts of files come only from other phones, until a server confirms them.
class EvidenceRetention {
  const EvidenceRetention({
    required DriftRescueMeshLocalStore store,
    required DriftEvidenceStore evidence,
    required DeviceEnvelopeSigner signer,
    required DateTime Function() clock,
  }) : _store = store,
       _evidence = evidence,
       _signer = signer,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DriftEvidenceStore _evidence;
  final DeviceEnvelopeSigner _signer;
  final DateTime Function() _clock;

  /// Deletes the evidence and its keys of reports that closed at least [keepFor]
  /// ago. The reports and their history stay. The encrypted files, unreadable
  /// from then on, are deleted with the other files that have no entry.
  Future<void> removeClosed({required Duration keepFor}) async {
    final now = _clock();
    final incidentIds = await _evidence.closedIncidentsWithEvidence(
      now.subtract(keepFor),
    );
    if (incidentIds.isEmpty) return;

    final actorId = (await _signer.identity()).deviceId;
    for (final incidentId in incidentIds) {
      await _store.database.transaction(() async {
        await _evidence.deleteEvidenceOfIncident(incidentId);
        await AuditLog(_store).record(
          'evidence.expired',
          actorId: actorId,
          incidentId: incidentId,
          now: now,
        );
      });
    }
  }
}

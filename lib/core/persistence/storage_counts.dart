import 'package:drift/drift.dart';

import '../protocol/receipt_state.dart';
import 'local_database.dart';
import 'repositories.dart';

/// How much is stored on this phone, never what it says.
class StorageCounts {
  const StorageCounts({
    required this.schemaVersion,
    required this.waitingReports,
    required this.unfinishedDrafts,
    required this.messages,
    required this.refusedReceipts,
    required this.refusedSessions,
    required this.carriedReports,
    required this.cancelledReports,
    required this.arrivedAgain,
    required this.refusedMessages,
    required this.evidenceFiles,
    required this.evidenceBytes,
  });

  final int schemaVersion;

  /// Reports with a message that is still only on this phone and not expired.
  final int waitingReports;
  final int unfinishedDrafts;

  /// Those of this phone about its own reports.
  final Map<ReceiptState, int> messages;
  final int refusedReceipts;

  /// How often a phone nearby was turned away, by the name of the reason.
  final Map<String, int> refusedSessions;

  /// Locked reports of other people that may still be passed on. One report can
  /// have several messages.
  final int carriedReports;

  /// Of other people. Only their cancellation is still passed on.
  final int cancelledReports;

  /// Messages of others that more than one phone brought.
  final int arrivedAgain;

  /// How often a message of another phone was not stored, by the name of the
  /// reason.
  final Map<String, int> refusedMessages;
  final int evidenceFiles;
  final int evidenceBytes;
}

Future<StorageCounts> readStorageCounts(
  RescueMeshDatabase database,
  DateTime now,
) async {
  final totals = await database
      .customSelect(
        '''
        SELECT
          (SELECT count(DISTINCT incident_id) FROM outbound_messages
            WHERE receipt_state IN ('queued', 'failed') AND expires_at > ?)
            + (SELECT count(*) FROM unsigned_incidents)
            AS waiting,
          (SELECT count(*) FROM incident_drafts WHERE status = 'editing')
            AS drafts,
          (SELECT count(*) FROM audit_events
            WHERE event_type = 'receipt.refused') AS refused,
          (SELECT count(DISTINCT audience_id) FROM inbound_messages AS message
            WHERE payload_type NOT IN
                ('message.receipt.v1', 'incident.cancelled.v1')
              AND NOT ${mustStaySql('message')}) AS carried,
          (SELECT count(*) FROM inbound_messages
            WHERE payload_type = 'incident.cancelled.v1') AS cancelled,
          (SELECT count(*) FROM inbound_ways WHERE number = 2) AS again,
          (SELECT count(*) FROM evidence_attachments) AS files,
          (SELECT coalesce(sum(stored_length), 0) FROM evidence_variants)
            AS bytes
      ''',
        variables: [Variable.withString(now.toUtc().toIso8601String())],
      )
      .getSingle();
  final states = await database.customSelect('''
    SELECT receipt_state, count(*) AS n FROM outbound_messages
    WHERE payload_type != 'message.receipt.v1'
    GROUP BY receipt_state
  ''').get();
  Future<Map<String, int>> refusalsIn(String table) async {
    final rows = await database
        .customSelect('SELECT reason, times FROM $table ORDER BY reason')
        .get();
    return {
      for (final row in rows)
        row.read<String>('reason'): row.read<int>('times'),
    };
  }

  final names = ReceiptState.values.asNameMap();
  return StorageCounts(
    schemaVersion: database.schemaVersion,
    waitingReports: totals.read<int>('waiting'),
    unfinishedDrafts: totals.read<int>('drafts'),
    messages: {
      for (final row in states)
        ?names[row.read<String>('receipt_state')]: row.read<int>('n'),
    },
    refusedReceipts: totals.read<int>('refused'),
    refusedSessions: await refusalsIn('refused_sessions'),
    carriedReports: totals.read<int>('carried'),
    cancelledReports: totals.read<int>('cancelled'),
    arrivedAgain: totals.read<int>('again'),
    refusedMessages: await refusalsIn('refused_messages'),
    evidenceFiles: totals.read<int>('files'),
    evidenceBytes: totals.read<int>('bytes'),
  );
}

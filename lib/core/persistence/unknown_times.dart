import 'package:drift/drift.dart';

import '../protocol/incident_payload.dart';
import '../protocol/unknown_time.dart';
import 'local_database.dart';

/// What somebody wrote or got while the clock of this phone was wrong by years
/// begins to age when the clock is right again. Otherwise it would look years
/// old, and be deleted at once.
Future<void> beginUnknownTimes(RescueMeshDatabase database, DateTime now) {
  if (isUnknownTime(now)) return Future.value();
  final ends = now.add(incidentLifetime);
  return database.transaction(() async {
    for (final (change, times) in [
      (
        'UPDATE inbound_messages SET received_at = ? WHERE received_at < ?',
        [now, earliestTime],
      ),
      (
        'UPDATE outbound_messages SET expires_at = ? WHERE expires_at >= ?',
        [ends, noEnd],
      ),
      (
        'UPDATE incident_drafts SET updated_at = ? WHERE updated_at < ?',
        [now, earliestTime],
      ),
      (
        'UPDATE sync_commands SET expires_at = ? WHERE expires_at >= ?',
        [ends, noEnd],
      ),
      // Too old for the server. The person still sees that it never arrived.
      (
        'UPDATE sync_commands SET expires_at = ? WHERE expires_at < ?',
        [now, earliestTime],
      ),
    ]) {
      await database.customUpdate(
        change,
        variables: [
          for (final time in times)
            Variable.withString(time.toUtc().toIso8601String()),
        ],
      );
    }
  });
}

import 'dart:convert';

import '../protocol/compact_form.dart';
import '../protocol/message_envelope.dart';
import '../security/server_keys.dart';
import 'local_database.dart';

/// Where the record stands that names other servers. Nothing else may take its
/// place.
const serverKeysSubject = 'server/keys';

/// Call it only with a message that the built-in server signed.
Future<void> storeServerKeys(RescueMeshDatabase database, String message) =>
    database.customStatement(
      'INSERT OR REPLACE INTO public_records '
      '(subject, payload_type, message, beginning) VALUES (?, ?, ?, 0)',
      [serverKeysSubject, PayloadType.serverKeys, message],
    );

/// What the phone learned before it was closed the last time.
Future<void> loadServerKeys(
  RescueMeshDatabase database,
  ServerKeys keys,
) async {
  final rows = await database
      .customSelect(
        "SELECT message FROM public_records WHERE subject = '$serverKeysSubject'",
      )
      .get();
  for (final row in rows) {
    final named = ServerKeys.namedIn(
      decodeCompact(base64Url.decode(base64Url.normalize(row.read('message')))),
    );
    if (named != null) keys.learn(named);
  }
}

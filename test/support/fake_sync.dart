import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:rescue/core/persistence/local_database.dart';
import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import 'memory_device_identities.dart';

/// The organisations of a server that is only in memory.
class FakeSyncServer implements SyncServer {
  /// The message ids of each push.
  final pushes = <List<String>>[];

  /// Every question, as the organisation and the cursor.
  final pulls = <(String, String?)>[];

  /// What it answers instead, one for each question.
  final problems = <AccountException>[];

  /// Message ids that it does not take, and why.
  final refuses = <String, CommandRefusal>{};

  /// A push with one of them is no push that it understands.
  final breaks = <String>{};

  /// What comes one after the other, for each organisation.
  final pages = <String, List<SyncPage?>>{};

  /// Holds back every answer until it completes.
  Completer<void>? answering;
  int closed = 0;
  DateTime at = DateTime.utc(2026, 8, 5, 9);

  Iterable<String> get received => pushes.expand((ids) => ids);

  @override
  Future<List<CommandResult>> push(PhoneAccount account, SyncPush push) async {
    final ids = [
      for (final command in push.toJson(at)['commands']! as List)
        (command as Map)['commandId'] as String,
    ];
    pushes.add(ids);
    await _answer();
    if (ids.any(breaks.contains)) {
      throw const AccountException(AccountProblem.refused);
    }
    return [
      for (final id in ids)
        switch (refuses[id]) {
          null => CommandAccepted(id, at),
          final reason => CommandRefused(id, reason),
        },
    ];
  }

  @override
  Future<SyncPage?> pull(
    PhoneAccount account,
    String organisationId, {
    String? after,
  }) async {
    pulls.add((organisationId, after));
    await _answer();
    final waiting = pages[organisationId] ?? const [];
    return waiting.isEmpty ? syncPage(after ?? 'start') : waiting.removeAt(0);
  }

  Future<void> _answer() async {
    await answering?.future;
    if (problems.isNotEmpty) throw problems.removeAt(0);
  }

  /// Ends what is under way, like a real connection.
  @override
  void close() {
    closed++;
    final answering = this.answering;
    this.answering = null;
    if (answering == null || answering.isCompleted) return;
    answering.completeError(const AccountException(AccountProblem.noAnswer));
  }
}

SyncPage syncPage(
  String cursor, {
  List<SyncChange> changes = const [],
  bool hasMore = false,
  bool startsAgain = false,
}) => SyncPage(
  changes: changes,
  cursor: cursor,
  hasMore: hasMore,
  startsAgain: startsAgain,
  serverTime: DateTime.utc(2026, 8, 5, 9),
);

SubjectChanged subject(String id, {String message = 'bWVzc2FnZQ'}) =>
    SubjectChanged(
      id,
      accountId: 'acc_other',
      writtenAt: DateTime.utc(2026, 8, 5, 8),
      message: message,
    );

/// What a coordinator asks [assigneeId] to do. [id] has 32 hexadecimal digits.
Future<SignedMessage> signedAssignment(
  DeviceEnvelopeSigner signer, {
  required String id,
  required String accountId,
  required String assigneeId,
  required String organisationId,
  required DateTime at,
  int counter = 1,
  String? regionId,
  Map<String, Object?> content = const {},
  Map<String, Object?> changes = const {},
}) => signedCommand(
  signer,
  payloadType: PayloadType.assignmentChanged,
  trustLevel: SenderTrustLevel.responder,
  id: id,
  organisationId: organisationId,
  at: at,
  counter: counter,
  regionId: regionId,
  payload: {
    'accountId': accountId,
    'assignmentId': 'task_$id',
    'assigneeId': assigneeId,
    'isOpen': true,
    'title': 'Check the bridge',
    'place': 'Bole, near the river',
    ...content,
  },
  changes: changes,
);

/// What a member says, signed by their phone.
Future<SignedMessage> signedCommand(
  DeviceEnvelopeSigner signer, {
  required String payloadType,
  required SenderTrustLevel trustLevel,
  required String id,
  required String organisationId,
  required DateTime at,
  required Map<String, Object?> payload,
  int counter = 1,
  String? regionId,
  Map<String, Object?> changes = const {},
}) async {
  final envelope = await signer.signJson({
    ...EnvelopeContent(
      envelopeId: 'env_$id',
      messageId: 'msg_$id',
      createdAt: at,
      expiresAt: at.add(const Duration(days: 3)),
      nodeId: (await signer.identity()).deviceId,
      logicalCounter: counter,
      priority: MessagePriority.normal,
      trustLevel: trustLevel,
      isExercise: true,
      audience: {
        'type': 'organisation',
        'organisationId': organisationId,
        'regionId': ?regionId,
      },
      hopLimit: 0,
      payloadType: payloadType,
      payloadHash: payloadHashOf(payload),
      encryption: const {'mode': 'unsealed'},
    ).toJson(),
    ...changes,
  });
  return (envelope: envelope, payload: payload);
}

/// The same as the server passes it on.
Future<SubjectChanged> assigned(
  String assigneeId, {
  String number = '1',
  String organisationId = 'org_fire',
  String? regionId,
  DateTime? writtenAt,
  Map<String, Object?> content = const {},
  Map<String, Object?> changes = const {},
}) async {
  const accountId = 'acc_coordinator';
  final at = writtenAt ?? DateTime.utc(2026, 8, 5, 8);
  final id = number * 32;
  final message = await signedAssignment(
    DeviceEnvelopeSigner(
      MemoryDeviceIdentities.withSeed(
        sha256.convert(utf8.encode('a coordinator')).bytes,
      ),
    ),
    id: id,
    accountId: accountId,
    assigneeId: assigneeId,
    organisationId: organisationId,
    regionId: regionId,
    at: at,
    content: content,
    changes: changes,
  );
  return SubjectChanged(
    ['assignment', 'task_$id', assigneeId, ?regionId].join('/'),
    accountId: accountId,
    writtenAt: at,
    message: base64Url.encode(encodeCompact(message)).replaceAll('=', ''),
  );
}

/// The emergency that the tests are about.
final testIncident = 'inc_${'5' * 32}';

/// What [accountId] says about an emergency, as the server passes it on.
/// [number] is one hexadecimal digit, from which the number of the message is
/// made.
Future<SubjectChanged> said(
  String accountId,
  String number, {
  Map<IncidentQuestion, IncidentAnswer> answers = const {},
  String? note,
  bool isDecision = false,
  String? incidentId,
  String organisationId = 'org_fire',
  String? regionId,
  DateTime? writtenAt,
  Map<String, Object?> content = const {},
  Map<String, Object?> changes = const {},
}) async {
  final at = writtenAt ?? DateTime.utc(2026, 8, 5, 8);
  final id = number * 32;
  final incident = incidentId ?? testIncident;
  final message = await signedCommand(
    DeviceEnvelopeSigner(
      MemoryDeviceIdentities.withSeed(
        sha256.convert(utf8.encode(accountId)).bytes,
      ),
    ),
    payloadType: PayloadType.incidentChanged,
    trustLevel: SenderTrustLevel.verifiedVolunteer,
    id: id,
    organisationId: organisationId,
    at: at,
    payload: {
      ...IncidentChange(
        accountId: accountId,
        incidentId: incident,
        answers: answers,
        note: note,
        isDecision: isDecision,
      ).toJson(),
      ...content,
    },
    changes: changes,
  );
  return SubjectChanged(
    ['incident', incident, 'msg_$id', ?regionId].join('/'),
    accountId: accountId,
    writtenAt: at,
    message: base64Url.encode(encodeCompact(message)).replaceAll('=', ''),
  );
}

/// The real rules and the real storage, in memory.
class SyncStockOnPhone {
  SyncStockOnPhone(
    DateTime Function() clock, {
    MemoryDeviceIdentities? identities,
  }) : database = RescueMeshDatabase.memory() {
    stock = StoredSyncStock(
      DriftRescueMeshLocalStore(database),
      signer: DeviceEnvelopeSigner(
        identities ??
            MemoryDeviceIdentities.withSeed(
              sha256.convert(utf8.encode('a phone')).bytes,
            ),
      ),
      isExercise: true,
      clock: clock,
    );
  }

  static const accountId = 'acc_abeba';

  final RescueMeshDatabase database;
  late final StoredSyncStock stock;

  /// "I can help", and its message id.
  Future<String> say({
    String organisationId = 'org_fire',
    String? regionId,
    Duration lasts = const Duration(hours: 4),
    String accountId = accountId,
  }) async {
    await stock.write([
      NewCommand.availability(
        accountId: accountId,
        organisationId: organisationId,
        regionId: regionId,
        lasts: lasts,
      ),
    ]);
    return (await stock.waiting(accountId)).last.id;
  }

  Future<Map<String, Object?>> row(String id) async =>
      (await database
              .customSelect(
                "SELECT * FROM sync_commands WHERE message_id = '$id'",
              )
              .getSingle())
          .data;

  /// What is stored of an organisation: subject and message.
  Future<Map<String, String>> subjects([
    String organisationId = 'org_fire',
  ]) async => {
    for (final row
        in await database
            .customSelect(
              'SELECT subject, message FROM sync_subjects '
              "WHERE organisation_id = '$organisationId' ORDER BY subject",
            )
            .get())
      row.read('subject'): row.read('message'),
  };
}

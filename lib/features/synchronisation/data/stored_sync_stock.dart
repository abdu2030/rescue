import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/identifiers/opaque_id.dart';
import '../../../core/persistence/local_database.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/persistence/unknown_times.dart';
import '../../../core/protocol/canonical_json.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/envelope_signing.dart';
import '../../assignments/domain/assignment.dart';
import '../../shared_incidents/domain/incident_change.dart';
import '../domain/sync_page.dart';
import '../domain/sync_push.dart';
import '../domain/sync_stock.dart';

/// Keeps what an organisation shares, and what this phone tells it, in the
/// encrypted storage.
class StoredSyncStock implements SyncStock {
  const StoredSyncStock(
    this._store, {
    required DeviceEnvelopeSigner signer,
    required this.isExercise,
    this.clock = DateTime.now,
  }) : _signer = signer;

  /// The server may be older than this app, and get an update.
  static const _putOffFor = Duration(days: 1);

  /// How long the last word about something stays readable on this phone.
  static const _keptFor = Duration(days: 7);

  static const _scope = 'organisation';
  static const _direction = 'pull';

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final bool isExercise;
  final DateTime Function() clock;

  RescueMeshDatabase get _database => _store.database;

  @override
  Stream<void> get changes => _database.tableUpdates(_commands);

  static const _commands = TableUpdateQuery.onTableName('sync_commands');

  Future<int> _change(String sql, List<String> values) async {
    final changed = await _database.customUpdate(
      sql,
      variables: [for (final value in values) Variable.withString(value)],
    );
    if (changed > 0) {
      _database.notifyUpdates({const TableUpdate('sync_commands')});
    }
    return changed;
  }

  Future<List<QueryRow>> _rows(String sql, List<String> values) => _database
      .customSelect(
        sql,
        variables: [for (final value in values) Variable.withString(value)],
      )
      .get();

  static String _text(DateTime time) => time.toUtc().toIso8601String();

  @override
  Future<void> write(List<NewCommand> commands) async {
    final nodeId = (await _signer.identity()).deviceId;
    final signed = [
      for (final command in commands) await _sign(command, nodeId),
    ];
    await _database.transaction(() async {
      for (final (i, command) in commands.indexed) {
        final content = signed[i].content;
        final subject = command.subject ?? signed[i].messageId;
        // Only what nobody has yet is replaced. What the server has still counts
        // when the person takes the new one back.
        await _change(
          '''
            DELETE FROM sync_commands
            WHERE account_id = ?1 AND subject = ?2
              AND has_left = 0 AND state = 'queued'
          ''',
          [command.accountId, subject],
        );
        await _database.customInsert(
          '''
            INSERT INTO sync_commands (
              message_id, account_id, organisation_id, region_id, subject,
              payload_type, envelope_json, payload_json, number, written_at,
              expires_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable.withString(signed[i].messageId),
            Variable.withString(command.accountId),
            Variable.withString(command.organisationId),
            Variable<String>(command.regionId),
            Variable.withString(subject),
            Variable.withString(command.payloadType),
            Variable.withString(canonicalizeJson(signed[i].toJson())),
            Variable.withString(canonicalizeJson(command.payload)),
            Variable.withInt(
              (content['logicalClock']! as Map)['counter'] as int,
            ),
            Variable.withString(_text(signed[i].createdAt)),
            Variable.withString(
              _text(
                // What was said stays true. How long somebody can help does not,
                // when nobody knows since when.
                command.subject == null
                    ? signed[i].expiresAt
                    : signed[i].createdAt.add(signed[i].lifetime),
              ),
            ),
          ],
        );
      }
      _database.notifyUpdates({const TableUpdate('sync_commands')});
    });
  }

  Future<MessageEnvelope> _sign(NewCommand command, String nodeId) async {
    final now = clock().toUtc();
    return _signer.sign(
      EnvelopeContent(
        envelopeId: newOpaqueId('env'),
        messageId: newOpaqueId('msg'),
        createdAt: now,
        expiresAt: now.add(NewCommand.lifetime),
        nodeId: nodeId,
        logicalCounter: await _store.nextLogicalCounter(nodeId),
        priority: MessagePriority.normal,
        trustLevel: command.trustLevel,
        isExercise: isExercise,
        audience: {
          'type': 'organisation',
          'organisationId': command.organisationId,
          'regionId': ?command.regionId,
        },
        // Only the server gets it. No phone passes it on.
        hopLimit: 0,
        payloadType: command.payloadType,
        payloadHash: payloadHashOf(command.payload),
        encryption: unsealedEncryption,
      ),
    );
  }

  @override
  Future<List<WaitingCommand>> waiting(String accountId) async {
    final now = clock().toUtc();
    // A clock that was set back must not hold up anything.
    final rows = await _rows(
      '''
        SELECT envelope_json, payload_json,
          CASE WHEN next_attempt_at IS NULL OR next_attempt_at > ?3 THEN ?2
            ELSE next_attempt_at END AS leaves_at
        FROM sync_commands
        WHERE account_id = ?1 AND state = 'queued' AND expires_at > ?2
        ORDER BY number
      ''',
      [accountId, _text(now), _text(now.add(_putOffFor))],
    );
    return [
      for (final row in rows)
        WaitingCommand((
          envelope: MessageEnvelope.fromJson(_json(row, 'envelope_json')),
          payload: _json(row, 'payload_json'),
        ), leavesAt: DateTime.parse(row.read('leaves_at'))),
    ];
  }

  static Map<String, Object?> _json(QueryRow row, String column) =>
      jsonDecode(row.read<String>(column)) as Map<String, Object?>;

  @override
  Future<List<ToldCommand>> told(String accountId) async {
    final rows = await _rows(
      '''
        SELECT * FROM sync_commands AS command
        WHERE account_id = ?1 AND number = (
          SELECT max(number) FROM sync_commands
          WHERE account_id = ?1 AND subject = command.subject
        )
        ORDER BY number DESC
      ''',
      [accountId],
    );
    return [
      for (final row in rows)
        ToldCommand(
          id: row.read('message_id'),
          organisationId: row.read('organisation_id'),
          regionId: row.readNullable('region_id'),
          payloadType: row.read('payload_type'),
          payload: _json(row, 'payload_json'),
          writtenAt: DateTime.parse(row.read('written_at')),
          expiresAt: DateTime.parse(row.read('expires_at')),
          hasLeft: row.read<int>('has_left') == 1,
          state: CommandState.values.byName(row.read('state')),
          refusal: CommandRefusal.values
              .asNameMap()[row.readNullable<String>('refusal')],
          receivedAt: switch (row.readNullable<String>('received_at')) {
            final time? => DateTime.parse(time),
            null => null,
          },
        ),
    ];
  }

  @override
  Future<List<Assignment>> assignments(String accountId) async => [
    for (final assignment in await allAssignments())
      if (assignment.assigneeId == accountId) assignment,
  ];

  @override
  Future<List<Assignment>> allAssignments() async {
    final rows = await _rows('''
      SELECT organisation_id, account_id, written_at, message
      FROM sync_subjects WHERE subject LIKE 'assignment/%'
      ORDER BY written_at DESC
    ''', const []);
    return [for (final row in rows) ?await _assignmentIn(row)];
  }

  /// Null when it is over, or not as it should be. The server says who wrote it, and
  /// the phone of that person signed what it says.
  static Future<Assignment?> _assignmentIn(QueryRow row) async {
    final organisationId = row.read<String>('organisation_id');
    try {
      final (:envelope, :payload) = decodeCompact(
        base64Url.decode(base64Url.normalize(row.read('message'))),
      );
      final audience = envelope.content['audience']! as Map<String, Object?>;
      if (payload
          case {
            'accountId': final String writer,
            'assignmentId': final String id,
            'assigneeId': final String assignee,
            'isOpen': true,
            'title': final String title,
            'place': final String place,
          }
          when writer == row.read<String>('account_id') &&
              envelope.payloadType == PayloadType.assignmentChanged &&
              envelope.hasRightAudience &&
              audience['organisationId'] == organisationId &&
              envelope.matchesPayload(payload) &&
              await hasValidSignature(envelope)) {
        return Assignment(
          id: id,
          organisationId: organisationId,
          assigneeId: assignee,
          regionId: audience['regionId'] as String?,
          incidentId: payload['incidentId'] as String?,
          title: title,
          place: place,
          writtenAt: DateTime.parse(row.read('written_at')),
        );
      }
    } on Object {
      // A later version of the server may say it in another way.
    }
    return null;
  }

  @override
  Future<List<SaidChange>> incidentChanges(String accountId) async {
    final own = await _rows(
      '''
        SELECT * FROM sync_commands
        WHERE account_id = ?1 AND payload_type = ?2
          AND (state = 'received' OR state = 'queued' AND expires_at > ?3)
      ''',
      [accountId, PayloadType.incidentChanged, _text(clock())],
    );
    final fetched = await _rows('''
      SELECT organisation_id, subject, account_id, written_at, message
      FROM sync_subjects WHERE subject LIKE 'incident/%'
    ''', const []);
    // What the server passes on says more, such as the area.
    return {
      for (final row in own) row.read<String>('message_id'): ?_ownChange(row),
      for (final said in fetched.map(_changeIn)) ?said?.id: ?said,
    }.values.toList();
  }

  static SaidChange? _ownChange(QueryRow row) =>
      switch (IncidentChange.read(_json(row, 'payload_json'))) {
        final content? => SaidChange(
          content,
          id: row.read('message_id'),
          organisationId: row.read('organisation_id'),
          writtenAt: DateTime.parse(row.read('written_at')),
          isConfirmed: row.read<String>('state') == 'received',
        ),
        null => null,
      };

  static final _incidentSubject = RegExp(
    r'^incident/(inc_[0-9a-f]{32})/(msg_[0-9a-f]{32})(?:/(.+))?$',
  );

  /// Null when it is not as it should be. The server says who wrote it. The
  /// signature stays in the message, but it says nothing more about the person.
  static SaidChange? _changeIn(QueryRow row) {
    final organisationId = row.read<String>('organisation_id');
    final subject = _incidentSubject.firstMatch(row.read('subject'));
    if (subject == null) return null;
    try {
      final (:envelope, :payload) = decodeCompact(
        base64Url.decode(base64Url.normalize(row.read('message'))),
      );
      final audience = envelope.content['audience']! as Map<String, Object?>;
      final content = IncidentChange.read(payload);
      if (content != null &&
          content.accountId == row.read<String>('account_id') &&
          content.incidentId == subject[1] &&
          envelope.messageId == subject[2] &&
          envelope.payloadType == PayloadType.incidentChanged &&
          envelope.hasRightAudience &&
          audience['organisationId'] == organisationId &&
          envelope.matchesPayload(payload)) {
        return SaidChange(
          content,
          id: envelope.messageId,
          organisationId: organisationId,
          regionId: subject[3],
          writtenAt: DateTime.parse(row.read('written_at')),
          isConfirmed: true,
        );
      }
    } on Object {
      // A later version of the server may say it in another way.
    }
    return null;
  }

  @override
  Future<void> haveLeft(Iterable<String> ids) =>
      _database.transaction(() async {
        for (final id in ids) {
          await _change(
            'UPDATE sync_commands SET has_left = 1 '
            'WHERE message_id = ? AND has_left = 0',
            [id],
          );
        }
      });

  @override
  Future<void> keepResults(List<CommandResult> results) =>
      _database.transaction(() async {
        for (final result in results) {
          switch (result) {
            case CommandAccepted(:final commandId, :final at):
              await _change(
                '''
                  UPDATE sync_commands
                  SET state = 'received', received_at = ?2, refusal = NULL
                  WHERE message_id = ?1 AND state = 'queued'
                ''',
                [commandId, _text(at)],
              );
            case CommandRefused(
              :final commandId,
              reason: CommandRefusal.notKnown,
            ):
              await _putOff(commandId, CommandRefusal.notKnown);
            case CommandRefused(:final commandId, :final reason):
              await _change(
                '''
                  UPDATE sync_commands SET state = 'refused', refusal = ?2
                  WHERE message_id = ?1 AND state = 'queued'
                ''',
                [commandId, reason.name],
              );
          }
        }
      });

  @override
  Future<void> putOff(String id) => _putOff(id, null);

  Future<void> _putOff(String id, CommandRefusal? refusal) =>
      _database.customUpdate(
        '''
          UPDATE sync_commands SET next_attempt_at = ?2, refusal = ?3
          WHERE message_id = ?1 AND state = 'queued'
        ''',
        variables: [
          Variable.withString(id),
          Variable.withString(_text(clock().add(_putOffFor))),
          Variable<String>(refusal?.name),
        ],
      );

  @override
  Future<bool> takeBack(String id) async =>
      await _change(
        'DELETE FROM sync_commands WHERE message_id = ? AND has_left = 0',
        [id],
      ) >
      0;

  Future<({SyncBookmark bookmark, int beginning, bool isBeginning})?> _mark(
    String accountId,
    String organisationId,
  ) async {
    final row = await _store.syncCursor(
      scopeType: _scope,
      scopeId: organisationId,
      direction: _direction,
    );
    if (row == null) return null;
    final json = jsonDecode(row.cursorJson) as Map<String, Object?>;
    if (json['accountId'] != accountId) return null;
    return (
      bookmark: SyncBookmark(
        cursor: row.position,
        fetchedAt: row.updatedAt,
        isComplete: json['isComplete']! as bool,
      ),
      beginning: json['beginning']! as int,
      isBeginning: json['isBeginning']! as bool,
    );
  }

  @override
  Future<SyncBookmark?> bookmark(
    String accountId,
    String organisationId,
  ) async => (await _mark(accountId, organisationId))?.bookmark;

  @override
  Future<void> keepPage(
    SyncPage page, {
    required String accountId,
    required String organisationId,
    required String? after,
  }) => _database.transaction(() async {
    final mark = await _mark(accountId, organisationId);
    if (mark?.bookmark.cursor != after) return;
    final beginning = (mark?.beginning ?? 0) + (page.startsAgain ? 1 : 0);
    for (final change in page.changes) {
      switch (change) {
        case SubjectChanged():
          await _database.customStatement(
            '''
              INSERT INTO sync_subjects (
                organisation_id, subject, account_id, written_at, message,
                beginning
              ) VALUES (?, ?, ?, ?, ?, ?)
              ON CONFLICT (organisation_id, subject) DO UPDATE SET
                account_id = excluded.account_id,
                written_at = excluded.written_at,
                message = excluded.message,
                beginning = excluded.beginning
            ''',
            [
              organisationId,
              change.subject,
              change.accountId,
              _text(change.writtenAt),
              change.message,
              beginning,
            ],
          );
        case SubjectRemoved():
          await _database.customStatement(
            'DELETE FROM sync_subjects '
            'WHERE organisation_id = ? AND subject = ?',
            [organisationId, change.subject],
          );
      }
    }
    final isBeginning = page.startsAgain || (mark?.isBeginning ?? false);
    if (isBeginning && !page.hasMore) {
      // What did not come again is gone.
      await _database.customStatement(
        'DELETE FROM sync_subjects '
        'WHERE organisation_id = ? AND beginning < ?',
        [organisationId, beginning],
      );
    }
    await _store.upsertSyncCursor(
      SyncCursorDraft(
        cursorId: '$_direction/$organisationId',
        scopeType: _scope,
        scopeId: organisationId,
        direction: _direction,
        position: page.cursor,
        updatedAt: clock(),
        cursorJson: canonicalizeJson({
          'accountId': accountId,
          'beginning': beginning,
          'isBeginning': isBeginning && page.hasMore,
          'isComplete': !page.hasMore,
        }),
      ),
    );
  });

  @override
  Future<void> keepOnly(
    String? accountId,
    Iterable<String> organisationIds, {
    DateTime? serverTime,
  }) => _database.transaction(() async {
    await beginUnknownTimes(_database, clock());
    final kept = {
      for (final id in organisationIds)
        if (accountId != null && await _mark(accountId, id) != null) id,
    };
    final there = await _rows('''
          SELECT organisation_id AS id FROM sync_subjects
          UNION SELECT scope_id FROM sync_cursors WHERE scope_type = '$_scope'
        ''', const []);
    for (final row in there) {
      final id = row.read<String>('id');
      if (!kept.contains(id)) await _forget(id);
    }
    await _change('DELETE FROM sync_commands WHERE expires_at < ?', [
      _text((serverTime ?? clock()).subtract(_keptFor)),
    ]);
  });

  Future<void> _forget(String organisationId) async {
    await _database.customStatement(
      'DELETE FROM sync_subjects WHERE organisation_id = ?',
      [organisationId],
    );
    await _database.customStatement(
      'DELETE FROM sync_cursors WHERE scope_type = ? AND scope_id = ?',
      [_scope, organisationId],
    );
  }

  @override
  Future<void> forgetAll() => _database.transaction(() async {
    await keepOnly(null, const []);
    await _change('DELETE FROM sync_commands', const []);
  });
}

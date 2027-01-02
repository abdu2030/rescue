import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/persistence/local_database.dart';
import '../../../core/persistence/repositories.dart';
import '../../../core/persistence/stored_server_keys.dart';
import '../../../core/protocol/canonical_json.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/server_keys.dart';
import '../../offline_maps/domain/map_edition.dart';
import '../domain/public_records.dart';
import '../domain/record_contents.dart';
import '../domain/records_page.dart';
import '../domain/records_stock.dart';

/// Keeps what the server tells everybody in the encrypted storage.
///
/// Blocked phones are read from there by `StoredKnownPhones`, so they count in
/// the same moment.
class StoredRecords implements RecordsStock {
  const StoredRecords(
    this._store, {
    required ServerKeys keys,
    this.clock = DateTime.now,
  }) : _keys = keys;

  /// Raise it when this version reads a kind of record, or a field, that the last
  /// one did not. Then the phone asks for everything again.
  static const readerVersion = 3;

  /// How long a phone without internet shows an alert that ended.
  static const _shownAfterEnd = Duration(days: 7);

  static const _scope = 'everybody';
  static const _direction = 'pull';

  final DriftRescueMeshLocalStore _store;
  final ServerKeys _keys;
  final DateTime Function() clock;

  RescueMeshDatabase get _database => _store.database;

  Future<({RecordsBookmark? bookmark, int beginning, bool isBeginning})>
  _mark() async {
    final row = await _store.syncCursor(
      scopeType: _scope,
      scopeId: _scope,
      direction: _direction,
    );
    if (row == null) return (bookmark: null, beginning: 0, isBeginning: false);
    final json = jsonDecode(row.cursorJson) as Map<String, Object?>;
    return (
      bookmark: json['reader'] == readerVersion
          ? RecordsBookmark(
              cursor: row.position,
              fetchedAt: row.updatedAt,
              isComplete: json['isComplete']! as bool,
            )
          : null,
      beginning: json['beginning']! as int,
      isBeginning: json['isBeginning']! as bool,
    );
  }

  @override
  Future<RecordsBookmark?> bookmark() async => (await _mark()).bookmark;

  @override
  Future<void> keepPage(RecordsPage page, {required String? after}) async {
    final news = switch (page.serverKeys) {
      final it? when _keys.isNews(it.named) => it,
      _ => null,
    };
    final isKept = await _database.transaction(() async {
      final mark = await _mark();
      if (mark.bookmark?.cursor != after) return false;
      final beginning = mark.beginning + (page.startsAgain ? 1 : 0);
      for (final change in page.changes) {
        await _keep(change, beginning);
      }
      if (news != null) await storeServerKeys(_database, news.message);

      final isBeginning = page.startsAgain || mark.isBeginning;
      if (isBeginning && !page.hasMore) {
        // What did not come again is gone.
        await _database.customStatement(
          'DELETE FROM public_records WHERE beginning < ? AND subject != ?',
          [beginning, serverKeysSubject],
        );
      }
      await _store.upsertSyncCursor(
        SyncCursorDraft(
          cursorId: '$_direction/$_scope',
          scopeType: _scope,
          scopeId: _scope,
          direction: _direction,
          position: page.cursor,
          updatedAt: clock(),
          cursorJson: canonicalizeJson({
            'reader': readerVersion,
            'beginning': beginning,
            'isBeginning': isBeginning && page.hasMore,
            'isComplete': !page.hasMore,
          }),
        ),
      );
      return true;
    });
    if (isKept && news != null) _keys.learn(news.named);
  }

  Future<void> _keep(RecordChange change, int beginning) async {
    // It stands beside the answer, and follows other rules.
    if (change.subject == serverKeysSubject) return;
    switch (change) {
      case RecordPublished(:final subject, :final payloadType, :final message):
        await _database.customStatement(
          'INSERT OR REPLACE INTO public_records '
          '(subject, payload_type, message, beginning) VALUES (?, ?, ?, ?)',
          [subject, payloadType, message, beginning],
        );
      case RecordRemoved(:final subject):
        await _database.customStatement(
          'DELETE FROM public_records WHERE subject = ?',
          [subject],
        );
      case RecordNotRead(:final subject):
        await _database.customStatement(
          'UPDATE public_records SET beginning = ? WHERE subject = ?',
          [beginning, subject],
        );
    }
  }

  @override
  Future<ServiceSettings> settings() async {
    final found = await _read(PayloadType.serviceSettings, settingsIn);
    return found.firstOrNull ?? const ServiceSettings();
  }

  @override
  Future<PublicRecords> load() async {
    final now = clock();
    final shownAfter = now.subtract(_shownAfterEnd);
    final mark = await bookmark();
    return PublicRecords(
      alerts: [
        for (final alert in await _read(PayloadType.publicAlertIssued, alertIn))
          if (alert.endsAt.isAfter(shownAfter)) alert,
      ],
      numbers: await _read(PayloadType.emergencyNumbers, numbersIn),
      maps: (await _read(
        PayloadType.download,
        (message) => switch (message.payload) {
          final Map<String, Object?> content when isMapOffer(content) =>
            MapEdition.fromJson(content),
          _ => null,
        },
      )).nonNulls.toList(),
      places: [
        for (final place in await _read(PayloadType.place, placeIn))
          if (!place.hasEnded(now)) place,
      ],
      fetchedAt: mark != null && mark.isComplete ? mark.fetchedAt : null,
    );
  }

  /// Everything was checked before it was stored. An earlier version of the app may
  /// have known other rules, so what does not fit any more is left out.
  Future<List<T>> _read<T>(
    String payloadType,
    T Function(SignedMessage message) read,
  ) async {
    final rows = await _database
        .customSelect(
          'SELECT message FROM public_records WHERE payload_type = ? '
          'ORDER BY subject',
          variables: [Variable.withString(payloadType)],
        )
        .get();
    return [
      for (final row in rows)
        if (decodeCompact(
              base64Url.decode(base64Url.normalize(row.read('message'))),
            )
            case final message
            when recordSubject(payloadType, message.payload) != null)
          read(message),
    ];
  }
}

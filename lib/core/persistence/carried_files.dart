import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../identifiers/opaque_id.dart';
import '../protocol/attached_file.dart';
import '../protocol/message_envelope.dart';
import 'file_pieces.dart';
import 'message_inbox.dart';
import 'repositories.dart';

enum PieceOutcome {
  /// It is stored, or it was here already.
  kept,

  /// It was the last one, and the whole file is right.
  complete,

  /// It is not the piece that the writer of the file signed.
  damaged,

  /// This phone does not want the file any more.
  notWanted,
}

/// The photos and recordings of other people on this phone, locked.
///
/// The pieces of a file come in their order. So one number says how far it came,
/// and any phone that has the file can go on from there. The number is stored
/// after the piece, so a piece that counts is always there.
class CarriedFiles {
  CarriedFiles({
    required DriftRescueMeshLocalStore store,
    required MessageInbox inbox,
    required Directory directory,
    this.mostBytes = 200 * 1024 * 1024,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _inbox = inbox,
       _directory = directory,
       _clock = clock;

  /// For everything of other people together (NFR-015). The messages come first,
  /// so files get only what these leave.
  final int mostBytes;

  /// Enough for the largest video.
  static const mostBytesOfWriter = AttachedFile.mostBytes;

  final DriftRescueMeshLocalStore _store;
  final MessageInbox _inbox;
  final Directory _directory;
  final DateTime Function() _clock;

  Future<void> _last = Future.value();
  bool _isCompared = false;

  /// One after the other, so that no file is deleted while a piece is written.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final turn = _last.then((_) => action());
    _last = turn.then<void>((_) {}, onError: (_) {});
    return turn;
  }

  /// The files that this phone has a place for, the most important first. All
  /// others are deleted.
  ///
  /// The place goes to the more important reports first. With the same priority,
  /// a file that has begun goes before a new one.
  Future<List<StoredFile>> load() => _inTurn(() async {
    await _deleteLeftFiles();
    if (!_isCompared) await _compareWithFolder();
    _isCompared = true;
    final places = await _places();
    final kept = {for (final place in places) (place.keyId, place.messageId)};
    for (final row in await _rows()) {
      final name = (
        row.read<String>('signature_key_id'),
        row.read<String>('message_id'),
      );
      if (kept.contains(name) || row.read<String>('state') == 'refused') {
        continue;
      }
      await _remove(row);
    }
    return places;
  });

  Future<List<StoredFile>> _places() async {
    final rows = await _store.database
        .customSelect(
          '''
          SELECT signature_key_id, message_id,
            json_extract(payload_json, '\$.file.bytes') AS bytes,
            coalesce(checked_pieces, 0) AS checked_pieces,
            (SELECT coalesce(sum(bytes), 0) FROM inbound_messages) AS messages
          FROM inbound_messages AS message
          LEFT JOIN carried_files USING (signature_key_id, message_id)
          WHERE payload_type = '${PayloadType.attachmentAdded}'
            AND expires_at > ? AND coalesce(state, 'open') != 'refused'
            AND NOT ${mustStaySql('message')}
          ORDER BY $priorityRank, checked_pieces IS NULL, received_at,
            message_id
        ''',
          variables: [Variable.withString(_clock().toUtc().toIso8601String())],
        )
        .get();
    if (rows.isEmpty) return const [];
    var room = mostBytes - rows.first.read<int>('messages');
    final roomOfWriter = <String, int>{};
    final places = <StoredFile>[];
    for (final row in rows) {
      final keyId = row.read<String>('signature_key_id');
      final bytes = row.read<int>('bytes');
      final own = roomOfWriter[keyId] ?? mostBytesOfWriter;
      if (bytes > min(room, own)) continue;
      room -= bytes;
      roomOfWriter[keyId] = own - bytes;
      places.add((
        keyId: keyId,
        messageId: row.read('message_id'),
        bytes: bytes,
        pieces: row.read('checked_pieces'),
      ));
    }
    return places;
  }

  /// Checks the next piece and stores it. Any other one changes nothing.
  Future<PieceOutcome> add({
    required String keyId,
    required String messageId,
    required int piece,
    required Uint8List data,
  }) => _inTurn(() async {
    final description = await _store.inbound(
      keyId: keyId,
      messageId: messageId,
    );
    if (description?.payloadType != PayloadType.attachmentAdded ||
        await _store.mustStay(description!)) {
      return PieceOutcome.notWanted;
    }
    final file = AttachedFile.fromPayload(jsonDecode(description.payloadJson));
    final row = await _row(keyId, messageId) ?? await _begin(keyId, messageId);
    if (row.read<String>('state') != 'open') return PieceOutcome.notWanted;
    if (piece != row.read<int>('checked_pieces')) return PieceOutcome.kept;
    if (!file.isPiece(piece, data)) {
      await _inbox.countUnreadable();
      return PieceOutcome.damaged;
    }

    await _write(row, data, at: piece * AttachedFile.pieceBytes);
    await _update(row, checkedPieces: piece + 1, state: 'open');
    if (piece + 1 < file.count) return PieceOutcome.kept;
    return _finish(description, file, row);
  });

  /// Compares the whole file with what its writer signed. The pieces alone do
  /// not prove that this phone can still read all of them.
  Future<PieceOutcome> _finish(
    StoredMessage description,
    AttachedFile file,
    QueryRow row,
  ) async {
    final found = await describeFile(_fileOf(row));
    if (found.hash == file.hash) {
      await _inbox.confirmFile(
        description,
        alsoStore: () =>
            _update(row, checkedPieces: file.count, state: 'complete'),
      );
      return PieceOutcome.complete;
    }
    await _inbox.countUnreadable();
    final broken = _firstDifference(found, file);
    if (broken != null) {
      await _update(row, checkedPieces: broken, state: 'open');
      return PieceOutcome.damaged;
    }
    // Every piece is what the writer signed, and the whole is not. Nobody can
    // ever complete such a file.
    await _update(row, checkedPieces: 0, state: 'refused');
    await _delete(_fileOf(row));
    return PieceOutcome.notWanted;
  }

  static int? _firstDifference(AttachedFile found, AttachedFile file) {
    for (var piece = 0; piece < file.count; piece++) {
      final start = piece * AttachedFile.hashBytes;
      for (var i = start; i < start + AttachedFile.hashBytes; i++) {
        if (i >= found.pieces.length || found.pieces[i] != file.pieces[i]) {
          return piece;
        }
      }
    }
    return null;
  }

  /// Null when this phone does not have all of it, or when the file may not
  /// travel on.
  Future<Uint8List?> read({
    required String keyId,
    required String messageId,
    required int from,
    required int length,
  }) async {
    final row = await _row(keyId, messageId);
    if (row == null ||
        from + length >
            row.read<int>('checked_pieces') * AttachedFile.pieceBytes) {
      return null;
    }
    final description = await _store.inbound(
      keyId: keyId,
      messageId: messageId,
    );
    if (description == null || await _store.mustStay(description)) return null;
    return readPart(_fileOf(row), from: from, length: length);
  }

  /// A message that is deleted takes its row here with it, but not the file.
  Future<void> _deleteLeftFiles() async {
    if (!await _directory.exists()) return;
    final known = {
      for (final row in await _rows()) row.read<String>('file_name'),
    };
    await for (final entry in _directory.list()) {
      if (entry is File && !known.contains(p.basename(entry.path))) {
        await _delete(entry);
      }
    }
  }

  /// After the app was closed in the middle of something, or the phone lost what
  /// it had written.
  Future<void> _compareWithFolder() async {
    for (final row in await _rows()) {
      if (row.read<String>('state') == 'refused') continue;
      final stored = _fileOf(row);
      final length = await stored.exists() ? await stored.length() : 0;
      final description = await _store.inbound(
        keyId: row.read('signature_key_id'),
        messageId: row.read('message_id'),
      );
      final file = AttachedFile.fromPayload(
        jsonDecode(description!.payloadJson),
      );
      final checked = row.read<int>('checked_pieces');
      if (length < min(checked * AttachedFile.pieceBytes, file.bytes)) {
        await _update(
          row,
          checkedPieces: length ~/ AttachedFile.pieceBytes,
          state: 'open',
        );
      } else if (checked == file.count && row.read<String>('state') == 'open') {
        await _finish(description, file, row);
      }
    }
  }

  Future<QueryRow> _begin(String keyId, String messageId) async {
    await _store.database.customStatement(
      '''
        INSERT INTO carried_files (signature_key_id, message_id, file_name)
        VALUES (?, ?, ?)
      ''',
      [keyId, messageId, '${newOpaqueId('file')}.rmev'],
    );
    return (await _row(keyId, messageId))!;
  }

  Future<void> _write(QueryRow row, Uint8List data, {required int at}) async {
    await _directory.create(recursive: true);
    final writer = await _fileOf(row).open(mode: FileMode.append);
    try {
      // A piece that was not counted may be there already, or a part of it.
      await writer.truncate(at);
      await writer.setPosition(at);
      await writer.writeFrom(data);
      await writer.flush();
    } finally {
      await writer.close();
    }
  }

  Future<void> _update(
    QueryRow row, {
    required int checkedPieces,
    required String state,
  }) => _store.database.customUpdate(
    '''
      UPDATE carried_files SET checked_pieces = ?, state = ?
      WHERE file_name = ?
    ''',
    variables: [
      Variable.withInt(checkedPieces),
      Variable.withString(state),
      Variable.withString(row.read('file_name')),
    ],
  );

  Future<void> _remove(QueryRow row) async {
    await _store.database.customStatement(
      'DELETE FROM carried_files WHERE file_name = ?',
      [row.read<String>('file_name')],
    );
    await _delete(_fileOf(row));
  }

  Future<void> _delete(File file) async {
    try {
      await file.delete();
    } on FileSystemException catch (error) {
      if (!await file.exists()) return;
      // The next start tries again.
      developer.log(
        'A file of another phone could not be deleted',
        name: 'rescuemesh.storage',
        error: error.runtimeType,
      );
    }
  }

  File _fileOf(QueryRow row) =>
      File(p.join(_directory.path, row.read<String>('file_name')));

  Future<List<QueryRow>> _rows() =>
      _store.database.customSelect('SELECT * FROM carried_files').get();

  Future<QueryRow?> _row(String keyId, String messageId) => _store.database
      .customSelect(
        '''
        SELECT * FROM carried_files
        WHERE signature_key_id = ? AND message_id = ?
      ''',
        variables: [Variable.withString(keyId), Variable.withString(messageId)],
      )
      .getSingleOrNull();
}

import 'dart:async';
import 'dart:typed_data';

import '../../../core/persistence/carried_files.dart';
import '../../../core/persistence/file_pieces.dart';
import '../../../core/persistence/outgoing_files.dart';
import '../domain/file_stock.dart';

/// The files next to the encrypted storage of this phone.
class StoredFileStock implements FileStock {
  const StoredFileStock({
    required OutgoingFiles own,
    required CarriedFiles carried,
  }) : _own = own,
       _carried = carried;

  final OutgoingFiles _own;
  final CarriedFiles _carried;

  @override
  Future<List<FileItem>> load() async {
    // Reading large files takes time. The new descriptions are a change of the
    // messages, which leads here again.
    unawaited(_own.describeNew().catchError((_) {}));
    final (own, carried) = await (_own.load(), _carried.load()).wait;
    return [...own.map(_item), ...carried.map(_item)];
  }

  static FileItem _item(StoredFile file) => FileItem(
    keyId: file.keyId,
    messageId: file.messageId,
    bytes: file.bytes,
    pieces: file.pieces,
  );

  @override
  Future<Uint8List?> read(
    FileItem item, {
    required int from,
    required int length,
  }) async =>
      await _own.read(
        keyId: item.keyId,
        messageId: item.messageId,
        from: from,
        length: length,
      ) ??
      await _carried.read(
        keyId: item.keyId,
        messageId: item.messageId,
        from: from,
        length: length,
      );

  @override
  Future<StoredPiece> add(
    FileItem item, {
    required int piece,
    required Uint8List data,
  }) async => switch (await _carried.add(
    keyId: item.keyId,
    messageId: item.messageId,
    piece: piece,
    data: data,
  )) {
    PieceOutcome.kept || PieceOutcome.complete => StoredPiece.kept,
    PieceOutcome.damaged => StoredPiece.damaged,
    PieceOutcome.notWanted => StoredPiece.notKept,
  };
}

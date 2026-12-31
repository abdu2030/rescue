import 'dart:async';
import 'dart:typed_data';

import 'package:rescue/core/protocol/attached_file.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/mesh_status/domain/file_stock.dart';
import 'package:rescue/features/mesh_status/domain/message_stock.dart';

/// Messages that are only in memory. By default there are none, and this phone
/// takes none.
class FakeMessageStock implements MessageStock {
  FakeMessageStock([List<StockItem> items = const []]) : items = [...items];

  final List<StockItem> items;

  @override
  final FakeFileStock files = FakeFileStock();

  /// The kinds that it says it takes.
  Set<String> kinds = const {};

  /// Makes [load] fail.
  bool isBroken = false;

  /// Never finds a message that it should give.
  bool isSlow = false;

  /// Holds back every message that it gets until it completes.
  Completer<void>? storing;

  /// Stores nothing of what it gets.
  bool isFull = false;

  /// Over how many phones the messages came that it gives.
  int hopsMade = 0;
  int loads = 0;

  /// How often it got something that is no message.
  int unreadable = 0;

  /// The numbers of the messages that it gave, and that it got.
  final given = <String>[];
  final taken = <String>[];

  /// What the other phone said about them.
  final proven = <String>[];
  final failures = <(String, PassOnFailure)>[];
  final _changes = StreamController<void>.broadcast();

  void add(Iterable<StockItem> more) {
    items.addAll(more);
    _changes.add(null);
  }

  @override
  Future<Set<String>> takes() async => kinds;

  @override
  Future<List<StockItem>> load() async {
    loads++;
    if (isBroken) throw StateError('broken');
    return [...items];
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<SignedMessage?> give(StockItem item) async {
    if (isSlow) return Completer<SignedMessage>().future;
    if (!items.contains(item)) return null;
    given.add(item.messageId);
    return unsignedMessage(item, hopsMade: hopsMade);
  }

  @override
  Future<TakenMessage> take(SignedMessage message) async {
    final envelope = message.envelope;
    taken.add(envelope.messageId);
    await storing?.future;
    if (isFull) return (isHere: false, receipt: null);
    items.removeWhere((item) => item.messageId == envelope.messageId);
    add([
      stockItem(
        envelope.messageId,
        keyId: envelope.signature.keyId,
        payloadType: envelope.payloadType,
        isSpent: envelope.isSpent,
      ),
    ]);
    if (envelope.payloadType == PayloadType.messageReceipt) {
      return (isHere: true, receipt: null);
    }
    return (
      isHere: true,
      receipt: unsignedMessage(
        stockItem(
          'receipt ${envelope.messageId}',
          payloadType: PayloadType.messageReceipt,
        ),
      ),
    );
  }

  @override
  Future<void> gotUnreadable() async => unreadable++;

  @override
  Future<void> wasTaken(
    SignedMessage message, {
    required SignedMessage? receipt,
    required String deviceId,
  }) async => proven.add(
    [message.envelope.messageId, ?receipt?.envelope.messageId].join(' > '),
  );

  @override
  Future<void> wasNotTaken(StockItem item, PassOnFailure reason) async =>
      failures.add((item.messageId, reason));
}

/// Files that are only in memory. By default there are none.
class FakeFileStock implements FileStock {
  /// What is here, by the number of the message that describes the file.
  final here = <String, Uint8List>{};

  /// How it must be. This phone has a place for these.
  final right = <String, Uint8List>{};

  /// Stores nothing of what it gets.
  bool isFull = false;

  /// Changes what leaves this phone.
  bool isDamaged = false;

  /// Never finds what it should give.
  bool isSilent = false;

  /// The pieces that came, as the number of the message and the piece.
  final taken = <(String, int)>[];

  /// The bytes that left.
  int given = 0;

  void place(String messageId, Uint8List file, {bool isHere = false}) {
    right[messageId] = file;
    here[messageId] = isHere ? file : Uint8List(0);
  }

  bool has(String messageId) =>
      here[messageId]!.length == right[messageId]!.length;

  @override
  Future<List<FileItem>> load() async => [
    for (final MapEntry(:key, :value) in right.entries)
      FileItem(
        keyId: 'key',
        messageId: key,
        bytes: value.length,
        pieces: AttachedFile.countFor(here[key]!.length),
      ),
  ];

  @override
  Future<Uint8List?> read(
    FileItem item, {
    required int from,
    required int length,
  }) async {
    if (isSilent) return Completer<Uint8List>().future;
    final file = here[item.messageId];
    if (file == null || from + length > file.length) return null;
    given += length;
    final part = file.sublist(from, from + length);
    if (isDamaged) part[0] ^= 1;
    return part;
  }

  @override
  Future<StoredPiece> add(
    FileItem item, {
    required int piece,
    required Uint8List data,
  }) async {
    taken.add((item.messageId, piece));
    if (isFull) return StoredPiece.notKept;
    final before = here[item.messageId]!;
    final whole = right[item.messageId]!;
    if (piece != AttachedFile.countFor(before.length)) return StoredPiece.kept;
    for (final (i, byte) in data.indexed) {
      if (whole[before.length + i] != byte) return StoredPiece.damaged;
    }
    here[item.messageId] = Uint8List.fromList([...before, ...data]);
    return StoredPiece.kept;
  }
}

/// May leave at once, unless told otherwise.
StockItem stockItem(
  String messageId, {
  String keyId = 'key',
  String payloadType = PayloadType.sosCreated,
  MessagePriority priority = MessagePriority.normal,
  String schemaVersion = envelopeSchemaVersion,
  int bytes = 1500,
  DateTime? leavesAt,
  bool stays = false,
  String? onlyFor,
  bool isSpent = false,
}) => StockItem(
  keyId: keyId,
  messageId: messageId,
  payloadType: payloadType,
  priority: priority,
  schemaVersion: schemaVersion,
  bytes: bytes,
  leavesAt: stays || isSpent ? null : leavesAt ?? DateTime.utc(2026),
  onlyFor: onlyFor,
  isSpent: isSpent,
);

/// In the right form, but with a signature that nobody made.
SignedMessage unsignedMessage(StockItem item, {int hopsMade = 0}) {
  const payload = {'n': 1};
  return (
    envelope: MessageEnvelope(
      content: EnvelopeContent(
        envelopeId: 'env ${item.messageId}',
        messageId: item.messageId,
        createdAt: DateTime.utc(2026),
        expiresAt: DateTime.utc(2027),
        nodeId: 'device',
        logicalCounter: 1,
        priority: MessagePriority.critical,
        trustLevel: SenderTrustLevel.guest,
        isExercise: true,
        audience: const {'type': 'incident', 'incidentId': 'inc'},
        hopLimit: 7,
        payloadType: item.payloadType,
        payloadHash: payloadHashOf(payload),
        encryption: unsealedEncryption,
      ).toJson(),
      signature: EnvelopeSignature(
        keyId: item.keyId,
        publicKey: 'x',
        value: 'x',
      ),
      hopsMade: hopsMade,
    ),
    payload: payload,
  );
}

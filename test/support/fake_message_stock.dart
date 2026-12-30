import 'dart:async';

import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/mesh_status/domain/message_stock.dart';

/// Messages that are only in memory. By default there are none, and this phone
/// takes none.
class FakeMessageStock implements MessageStock {
  FakeMessageStock([List<StockItem> items = const []]) : items = [...items];

  final List<StockItem> items;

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
        isSpent: envelope.hopsMade >= envelope.hopLimit,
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

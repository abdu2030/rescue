import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import 'file_stock.dart';

/// Something that a signed message names.
abstract interface class NamedMessage {
  /// The key that signed it. Together with [messageId] it names one message.
  String get keyId;
  String get messageId;
}

/// A message on this phone, without what it says.
class StockItem implements NamedMessage {
  const StockItem({
    required this.keyId,
    required this.messageId,
    required this.payloadType,
    required this.priority,
    required this.schemaVersion,
    required this.bytes,
    required this.leavesAt,
    this.onlyFor,
    this.isSpent = false,
  });

  @override
  final String keyId;
  @override
  final String messageId;
  final String payloadType;
  final MessagePriority priority;
  final String schemaVersion;

  /// The message with its payload. At least as much as it needs.
  final int bytes;

  /// From when on it may go to another phone. Null when it must stay here.
  final DateTime? leavesAt;

  /// The only device that may get it. Null when every phone may carry it.
  final String? onlyFor;

  /// Carried over as many phones as it may. A copy that came over fewer phones
  /// could still travel on.
  final bool isSpent;

  /// Whether it still travels when a phone is almost empty (MESH-007).
  bool get travelsAlways =>
      priority == MessagePriority.critical ||
      payloadType == PayloadType.messageReceipt;
}

/// Whether a message is here now, and the signed receipt that says so.
typedef TakenMessage = ({bool isHere, SignedMessage? receipt});

/// The messages on this phone, its own and those of others.
abstract interface class MessageStock {
  /// The kinds of messages that this phone has a place for.
  Future<Set<String>> takes();

  /// Everything that is here, the most important first.
  Future<List<StockItem>> load();

  /// Fires after [load] may have another answer.
  Stream<void> get changes;

  /// The message for the next phone, or null when it may not leave any more.
  Future<SignedMessage?> give(StockItem item);

  /// The device [deviceId] has the message now. [receipt] proves it, unless the
  /// message was itself a receipt, or describes a file that is not there yet.
  Future<void> wasTaken(
    SignedMessage message, {
    required SignedMessage? receipt,
    required String deviceId,
  });

  /// The other phone may have the message, but did not say so.
  Future<void> wasNotTaken(StockItem item, PassOnFailure reason);

  /// Checks a message of another phone and stores it.
  Future<TakenMessage> take(SignedMessage message);

  /// Another phone gave something that is no message.
  Future<void> gotUnreadable();

  /// The files that some of the messages describe.
  FileStock get files;
}

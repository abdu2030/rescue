import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../core/protocol/refusal_pauses.dart';

/// A report that is on this phone, and that the coordination centre has not
/// confirmed.
class UploadItem implements NamedMessage {
  const UploadItem({
    required this.keyId,
    required this.messageId,
    required this.priority,
    required this.leavesAt,
  });

  @override
  final String keyId;
  @override
  final String messageId;
  final MessagePriority priority;

  /// Later than now for a report that waits for its turn.
  final DateTime leavesAt;
}

/// The reports of this phone and those that it carries for others.
abstract interface class UploadStock {
  /// The most important ones first.
  Future<List<UploadItem>> load();

  /// Fires when [load] may have another result.
  Stream<void> get changes;

  /// Null when it may not leave any more. From now on the server may have it.
  Future<SignedMessage?> give(UploadItem item);

  /// Keeps the [receipt] for [message], and lets it travel back to the writer.
  /// Returns false when it does not prove that the coordination centre has it.
  Future<bool> wasReceived(SignedMessage message, SignedMessage receipt);

  Future<void> wasNotReceived(UploadItem item, PassOnFailure reason);
}

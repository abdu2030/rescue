import 'message_envelope.dart';
import 'receipt_state.dart';

/// Why a message was refused. Codes, so that every phone can show the reason in
/// its own language.
enum RefusalReason { duplicate, notEnoughInformation, outsideArea, other }

/// What a receipt says. Its envelope adds who says it and when, and the
/// signature proves that.
class DeliveryReceipt {
  DeliveryReceipt({required this.messageId, required this.state, this.reason}) {
    if (!_minimumTrustLevels.containsKey(state)) {
      throw ArgumentError.value(state.name, 'state', 'needs no receipt');
    }
    if ((state == ReceiptState.rejected) != (reason != null)) {
      throw ArgumentError.value(reason, 'reason', 'only a refusal has one');
    }
  }

  /// Throws [FormatException] for anything that is not exactly a receipt.
  factory DeliveryReceipt.fromPayload(Map<String, Object?> payload) {
    final messageId = payload['messageId'];
    final state = ReceiptState.values.asNameMap()[payload['state']];
    final reason = RefusalReason.values.asNameMap()[payload['reason']];
    if (messageId is! String || messageId.isEmpty || state == null) {
      throw const FormatException('The receipt is malformed.');
    }
    try {
      final receipt = DeliveryReceipt(
        messageId: messageId,
        state: state,
        reason: reason,
      );
      if (payload.length == receipt.toPayload().length) return receipt;
    } on ArgumentError {
      // Reported below.
    }
    throw const FormatException('The receipt is malformed.');
  }

  /// The message that this receipt is about.
  final String messageId;
  final ReceiptState state;
  final RefusalReason? reason;

  /// Any phone can say what it did itself. Only the coordination centre and its
  /// people can speak for the centre.
  SenderTrustLevel get minimumTrustLevel => _minimumTrustLevels[state]!;

  /// What a phone says about itself. Such a receipt names two phones that were
  /// near each other, or near the same third one.
  static final wordsOfPhones = {
    for (final MapEntry(key: state, value: level)
        in _minimumTrustLevels.entries)
      if (level == SenderTrustLevel.guest) state,
  };

  bool get isWordOfPhone => wordsOfPhones.contains(state);

  Map<String, Object?> toPayload() => {
    'messageId': messageId,
    'state': state.name,
    if (reason case final reason?) 'reason': reason.name,
  };

  static const _minimumTrustLevels = <ReceiptState, SenderTrustLevel>{
    ReceiptState.relayed: SenderTrustLevel.guest,
    ReceiptState.uploaded: SenderTrustLevel.guest,
    ReceiptState.received: SenderTrustLevel.organisation,
    ReceiptState.acknowledged: SenderTrustLevel.responder,
    ReceiptState.verified: SenderTrustLevel.responder,
    ReceiptState.rejected: SenderTrustLevel.responder,
  };
}

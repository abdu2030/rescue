import 'dart:convert';

import 'compact_form.dart';
import 'message_envelope.dart';

/// What a phone with internet hands to the coordination centre at once. See
/// `docs/protocol/gateway-batch-v1.md`.
class GatewayBatch {
  GatewayBatch(this.id, Iterable<SignedMessage> messages)
    : messages = List.unmodifiable([
        for (final message in messages)
          base64Url.encode(encodeCompact(message)).replaceAll('=', ''),
      ]);

  static const mostMessages = 20;

  /// The description of a photo or recording is missing. The answer of the centre
  /// would say that the file arrived, and files cannot be uploaded yet.
  static const payloadTypes = {
    PayloadType.sosCreated,
    PayloadType.reportCreated,
    PayloadType.incidentCorrected,
    PayloadType.incidentCancelled,
  };

  /// The server answers a repeated request with the same id in the same way.
  final String id;

  /// In the compact form, as base64url.
  final List<String> messages;

  bool hasSameMessagesAs(GatewayBatch other) =>
      messages.join(' ') == other.messages.join(' ');

  Map<String, Object?> toJson() => {
    'type': 'gateway.batch.v1',
    'batchId': id,
    'messages': messages,
  };

  /// The receipt for each message, or null for one that the server refused.
  ///
  /// Throws [FormatException] for everything that is no answer to this batch. The
  /// receipts still have to be checked.
  List<SignedMessage?> readAnswer(Object? json) {
    if (json case {
      'type': 'gateway.answer.v1',
      'batchId': final String batchId,
      'results': final List<Object?> results,
    } when batchId == id && results.length == messages.length) {
      return [for (final result in results) _receiptIn(result)];
    }
    throw const FormatException('This is no answer to the batch.');
  }

  static SignedMessage? _receiptIn(Object? result) => switch (result) {
    {'outcome': 'received', 'receipt': final String receipt} => decodeCompact(
      base64Url.decode(base64Url.normalize(receipt)),
    ),
    {'outcome': 'refused', 'reason': String()} => null,
    _ => throw const FormatException('The answer has an unknown result.'),
  };
}

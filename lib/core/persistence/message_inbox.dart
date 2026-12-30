import 'dart:convert';

import '../protocol/canonical_json.dart';
import '../protocol/compact_form.dart';
import '../protocol/delivery_receipt.dart';
import '../protocol/incident_payload.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../security/envelope_signing.dart';
import 'delivery_receipts.dart';
import 'repositories.dart';

/// Why this phone did not store a message of another phone.
enum MessageRefusal {
  /// Somebody changed it, or it is not from the device that it names.
  notValid,

  /// Something that this phone does not take, such as a readable report, a rank
  /// that nobody can prove, or practice mixed with real use.
  notAllowed,
  tooOld,

  /// An organisation withdrew the device that wrote it.
  revoked,
  full,
  failed,
}

class MessageRefusedException implements Exception {
  const MessageRefusedException(this.reason);

  final MessageRefusal reason;
}

/// The only way for messages of other phones into this one.
class MessageInbox {
  const MessageInbox({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    required DeliveryReceipts receipts,
    required bool isExercise,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _receipts = receipts,
       _isExercise = isExercise,
       _clock = clock;

  /// Locked messages for the coordination centre. Public alerts are missing,
  /// because this phone cannot check yet that an organisation wrote them.
  static const _reports = {
    PayloadType.sosCreated,
    PayloadType.reportCreated,
    PayloadType.incidentCorrected,
    PayloadType.incidentCancelled,
  };

  /// None has more than 16 KB, so all together stay below 200 MB (NFR-015).
  static const mostMessages = 10000;

  /// Others stop needing a message then, whatever its writer says.
  static const lifetime = incidentLifetime;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final DeliveryReceipts _receipts;
  final bool _isExercise;
  final DateTime Function() _clock;

  /// The kinds of messages that this phone has a place for.
  Future<Set<String>> takes() async {
    await removeOld();
    return {
      if (!await _isFull) ..._reports,
      // About its own reports, so they are always welcome.
      PayloadType.messageReceipt,
    };
  }

  Future<bool> get _isFull async => await _store.inboundCount() >= mostMessages;

  /// Checks a message and stores it. Returns the receipt of this phone, which
  /// says that the message is here. A receipt does not get a receipt.
  ///
  /// Throws a [MessageRefusedException], and counts the reason.
  Future<SignedMessage?> take(SignedMessage message) => _counted(() async {
    final (:envelope, :payload) = message;
    if (envelope.payloadType == PayloadType.messageReceipt) {
      await _takeOwnReceipt(message);
      return null;
    }
    await _checkReport(message);

    final now = _clock().toUtc();
    final receipt = DeliveryReceipt(
      messageId: envelope.messageId,
      state: ReceiptState.relayed,
    );
    final ownId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(ownId);
    final signed = await signReceipt(
      _signer,
      receipt,
      about: envelope,
      logicalCounter: counter,
      now: now,
    );
    final answer = (envelope: signed, payload: receipt.toPayload());
    final isNew = await _store.storeInboundAndQueueReceipt(
      inbound: _draftOf(message, ReceiptState.relayed),
      receivedAt: now,
      receipt: _draftOf(answer, ReceiptState.queued, logicalCounter: counter),
      queuedAt: now,
    );
    if (isNew) return answer;
    // It came from two phones. Both get the same receipt.
    final before = await _store.sentReceipt(
      messageId: envelope.messageId,
      authorId: envelope.senderId,
    );
    return before == null ? answer : messageOf(before);
  });

  /// Checks what the device [deviceId] answered to the message [about], which
  /// this phone gave it. Returns false when that proves nothing.
  ///
  /// The receipt belongs to whoever wrote the message. When that is another
  /// phone, this one keeps it for that phone.
  Future<bool> takeAnswer(
    SignedMessage answer, {
    required MessageEnvelope about,
    required String deviceId,
  }) async {
    try {
      await _counted(() async {
        final (:envelope, :payload) = answer;
        final receipt = _receiptIn(answer);
        if (receipt.messageId != about.messageId ||
            receipt.state != ReceiptState.relayed ||
            envelope.senderId != deviceId ||
            envelope.addressee != about.senderId) {
          throw const MessageRefusedException(MessageRefusal.notValid);
        }
        if (about.senderId == (await _signer.identity()).deviceId) {
          return _takeOwnReceipt(answer);
        }
        _checkFrame(envelope);
        await _checkAuthor(answer);
        await _store.saveInbound(
          _draftOf(answer, ReceiptState.relayed),
          _clock().toUtc(),
        );
      });
      return true;
    } on MessageRefusedException {
      return false;
    }
  }

  /// Deletes messages of others that nobody needs any more. They say who was
  /// near whom, so they stay no longer than they must.
  Future<void> removeOld() => _store.removeOldMessages(
    now: _clock(),
    receivedBefore: _clock().subtract(lifetime),
  );

  Future<void> _takeOwnReceipt(SignedMessage message) async {
    _receiptIn(message);
    final outcome = await _receipts.accept(
      message.envelope.toJson(),
      message.payload as Map<String, Object?>,
    );
    final refusal = switch (outcome) {
      ReceiptOutcome.accepted || ReceiptOutcome.alreadyKnown => null,
      ReceiptOutcome.malformed ||
      ReceiptOutcome.invalidSignature => MessageRefusal.notValid,
      ReceiptOutcome.unknownMessage ||
      ReceiptOutcome.exerciseMismatch ||
      ReceiptOutcome.notAuthorised => MessageRefusal.notAllowed,
      ReceiptOutcome.tooMany => MessageRefusal.full,
    };
    if (refusal != null) throw MessageRefusedException(refusal);
  }

  DeliveryReceipt _receiptIn(SignedMessage message) {
    if (message.payload case final Map<String, Object?> payload
        when message.envelope.payloadType == PayloadType.messageReceipt) {
      try {
        return DeliveryReceipt.fromPayload(payload);
      } on FormatException {
        // Reported below.
      }
    }
    throw const MessageRefusedException(MessageRefusal.notValid);
  }

  Future<void> _checkReport(SignedMessage message) async {
    final (:envelope, :payload) = message;
    final mayComeHere =
        _reports.contains(envelope.payloadType) &&
        envelope.encryptionMode == sealedMode &&
        payload is String &&
        // No device can prove more yet, see [nobodyIsRegistered].
        envelope.claimedTrustLevel == SenderTrustLevel.guest &&
        envelope.senderId != (await _signer.identity()).deviceId;
    if (!mayComeHere) {
      throw const MessageRefusedException(MessageRefusal.notAllowed);
    }
    _checkFrame(envelope);
    await _checkAuthor(message);
    if (await _isFull) {
      await removeOld();
      if (await _isFull) {
        throw const MessageRefusedException(MessageRefusal.full);
      }
    }
  }

  void _checkFrame(MessageEnvelope envelope) {
    if (envelope.isExercise != _isExercise) {
      throw const MessageRefusedException(MessageRefusal.notAllowed);
    }
    if (!_clock().isBefore(envelope.expiresAt)) {
      throw const MessageRefusedException(MessageRefusal.tooOld);
    }
    if (envelope.expiresAt.difference(envelope.createdAt) > lifetime) {
      throw const MessageRefusedException(MessageRefusal.notAllowed);
    }
  }

  /// Last, because a signature takes the most time.
  Future<void> _checkAuthor(SignedMessage message) async {
    final (:envelope, :payload) = message;
    if (!envelope.matchesPayload(payload) ||
        !await hasValidSignature(envelope)) {
      throw const MessageRefusedException(MessageRefusal.notValid);
    }
    if (await _store.isRevoked(envelope.senderId)) {
      throw const MessageRefusedException(MessageRefusal.revoked);
    }
  }

  /// One number for each reason. Neither the message nor the phone is kept.
  Future<T> _counted<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      final reason = error is MessageRefusedException
          ? error.reason
          : MessageRefusal.failed;
      try {
        await _store.countRefusedMessage(reason.name, _clock());
      } on Object {
        // Counting must not hide the reason itself.
      }
      throw MessageRefusedException(reason);
    }
  }

  static StoredMessageDraft _draftOf(
    SignedMessage message,
    ReceiptState state, {
    int logicalCounter = 0,
  }) {
    final (:envelope, :payload) = message;
    final audience = envelope.content['audience']! as Map<String, Object?>;
    return StoredMessageDraft(
      envelopeId: envelope.envelopeId,
      messageId: envelope.messageId,
      schemaVersion: envelopeSchemaVersion,
      payloadType: envelope.payloadType,
      priority: envelope.priority.name,
      audienceType: audience['type']! as String,
      audienceId: envelope.addressee ?? audience['incidentId'] as String?,
      hopLimit: envelope.hopLimit,
      payloadHash: payloadHashOf(payload),
      signatureKeyId: envelope.signature.keyId,
      encryptionMode: envelope.encryptionMode,
      receiptState: state.name,
      expiresAt: envelope.expiresAt,
      envelopeJson: canonicalizeJson(envelope.toJson()),
      payloadJson: canonicalizeJson(payload),
      logicalCounter: logicalCounter,
    );
  }
}

/// What was stored, as it was signed.
SignedMessage messageOf(StoredMessage stored) => (
  envelope: MessageEnvelope.fromJson(
    jsonDecode(stored.sealedEnvelopeJson ?? stored.envelopeJson)
        as Map<String, Object?>,
  ),
  payload: jsonDecode(stored.sealedPayloadJson ?? stored.payloadJson) as Object,
);

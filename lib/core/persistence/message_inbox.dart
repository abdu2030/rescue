import 'dart:convert';

import '../protocol/attached_file.dart';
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
  /// Somebody changed it, it is not from the device that it names, or its writer
  /// used one number for two things.
  notValid,

  /// Something that this phone does not take, such as a readable report, a rank
  /// that nobody can prove, or practice mixed with real use.
  notAllowed,
  tooOld,

  /// An organisation withdrew the device that wrote it.
  revoked,

  /// Its writer has used its share, or this phone is full of messages that
  /// matter more.
  full,
  failed,

  /// A receipt from which its reader would learn nothing new. That happens all
  /// the time, so nobody counts it.
  notNeeded,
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
    PayloadType.attachmentAdded,
  };

  /// None has more than 16 KB, so all together stay below 200 MB (NFR-015).
  static const mostMessages = 10000;

  /// Of phones that say the same about one message. More would not help its
  /// writer.
  static const _mostReceipts = 3;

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
    return const {..._reports, PayloadType.messageReceipt};
  }

  /// Checks a message and stores it. Returns the receipt of this phone, which
  /// says that the message is here. A receipt does not get a receipt. The
  /// description of a file gets one once the whole file is here too, see
  /// [confirmFile].
  ///
  /// Throws a [MessageRefusedException], and counts the reason.
  Future<SignedMessage?> take(SignedMessage message) => _counted(() async {
    final (:envelope, :payload) = message;
    if (envelope.payloadType == PayloadType.messageReceipt) {
      await _takeReceipt(message);
      return null;
    }
    await _checkReport(message);

    final now = _clock().toUtc();
    final inbound = _draftOf(message, ReceiptState.relayed);
    final isFile = envelope.payloadType == PayloadType.attachmentAdded;
    final again = await _store.storeAgain(inbound, now);
    if (again == InboundOutcome.contradicts) throw _contradicts;
    if (again != null) {
      // Both phones that brought it get the same receipt.
      final before = await _receiptFor(envelope);
      if (before != null || isFile) return before;
    }
    final receipt = isFile
        ? null
        : await _newReceipt(envelope, ReceiptState.relayed, now);
    final outcome = await _store.storeInbound(
      inbound: inbound,
      receivedAt: now,
      mostMessages: mostMessages,
      receipt: receipt?.stored,
    );
    switch (outcome) {
      case InboundOutcome.stored:
        return receipt?.message;
      case InboundOutcome.noRoom:
        throw const MessageRefusedException(MessageRefusal.full);
      case InboundOutcome.contradicts:
        throw _contradicts;
      case InboundOutcome.alreadyHere:
        // Another phone brought it a moment ago.
        return await _receiptFor(envelope) ?? receipt?.message;
    }
  });

  Future<({SignedMessage message, StoredMessageDraft stored})> _newReceipt(
    MessageEnvelope about,
    ReceiptState state,
    DateTime now,
  ) async {
    final receipt = DeliveryReceipt(messageId: about.messageId, state: state);
    final ownId = (await _signer.identity()).deviceId;
    final counter = await _store.nextLogicalCounter(ownId);
    final envelope = await signReceipt(
      _signer,
      receipt,
      about: about,
      logicalCounter: counter,
      now: now,
    );
    final message = (envelope: envelope, payload: receipt.toPayload());
    return (
      message: message,
      stored: _draftOf(message, ReceiptState.queued, logicalCounter: counter),
    );
  }

  /// This phone has the whole file that [description] is about, and compared it.
  /// The receipt goes to the writer of the file. [alsoStore] runs in the same
  /// transaction.
  Future<void> confirmFile(
    StoredMessage description, {
    required Future<void> Function() alsoStore,
  }) async {
    final about = messageOf(description).envelope;
    final now = _clock().toUtc();
    final receipt = await _receiptFor(about) == null
        ? await _newReceipt(about, ReceiptState.relayed, now)
        : null;
    await _store.database.transaction(() async {
      await alsoStore();
      if (receipt != null) await _store.enqueueOutbound(receipt.stored, now);
    });
  }

  /// This phone has handed the message to the coordination centre over the
  /// internet, and signs that. Whether it arrived there, only the centre can say.
  /// When its word is here, that of this phone would tell nobody anything new.
  Future<void> confirmUpload({
    required String keyId,
    required String messageId,
  }) async {
    const uploaded = ReceiptState.uploaded;
    final now = _clock().toUtc();
    final carried = await _store.inbound(keyId: keyId, messageId: messageId);
    if (carried == null) {
      final own = await _store.outboundByMessageId(messageId);
      if (own == null || own.signatureKeyId != keyId) return;
      final about = messageOf(own).envelope;
      return _takeOwnReceipt((await _newReceipt(about, uploaded, now)).message);
    }
    final about = messageOf(carried).envelope;
    if (await _receiptFor(about, uploaded) != null ||
        await _hasWordOfCentre(about)) {
      return;
    }
    final receipt = await _newReceipt(about, uploaded, now);
    await _store.database.transaction(() async {
      if (await _hasWordOfCentre(about)) return;
      await _store.enqueueOutbound(receipt.stored, now);
    });
  }

  Future<bool> _hasWordOfCentre(MessageEnvelope about) async {
    final here = await _store.carriedReceipts(
      messageId: about.messageId,
      authorId: about.senderId,
    );
    return !here.every(DeliveryReceipt.wordsOfPhones.contains);
  }

  static const _contradicts = MessageRefusedException(MessageRefusal.notValid);

  /// What this phone said when the message came for the first time.
  Future<SignedMessage?> _receiptFor(
    MessageEnvelope envelope, [
    ReceiptState state = ReceiptState.relayed,
  ]) async {
    final receipt = await _store.sentReceipt(
      messageId: envelope.messageId,
      authorId: envelope.senderId,
      state: state,
    );
    return receipt == null ? null : messageOf(receipt);
  }

  /// Something came that is no message, or not the piece of a file that its
  /// writer signed.
  Future<void> countUnreadable() =>
      _store.countRefusedMessage(MessageRefusal.notValid.name, _clock());

  /// Checks what the device [deviceId] answered to the message [about], which
  /// this phone gave it. Returns false when that proves nothing.
  ///
  /// The receipt belongs to whoever wrote the message. When that is another
  /// phone, this one keeps it for that phone.
  Future<bool> takeAnswer(
    SignedMessage answer, {
    required MessageEnvelope about,
    required String deviceId,
  }) => _takeAnswer(
    answer,
    about: about,
    isRight: (receipt) =>
        receipt.state == ReceiptState.relayed &&
        answer.envelope.senderId == deviceId,
  );

  /// Checks what the server of the coordination centre answered to the message
  /// [about], which this phone uploaded. Returns false when that proves nothing.
  Future<bool> takeAnswerOfCentre(
    SignedMessage answer, {
    required MessageEnvelope about,
  }) async {
    final isProven = await _takeAnswer(
      answer,
      about: about,
      isRight: (receipt) => !receipt.isWordOfPhone,
    );
    if (isProven) {
      await confirmUpload(
        keyId: about.signature.keyId,
        messageId: about.messageId,
      );
    }
    return isProven;
  }

  Future<bool> _takeAnswer(
    SignedMessage answer, {
    required MessageEnvelope about,
    required bool Function(DeliveryReceipt receipt) isRight,
  }) async {
    try {
      await _counted(() async {
        final (:envelope, payload: _) = answer;
        final receipt = _receiptIn(answer);
        if (receipt.messageId != about.messageId ||
            envelope.addressee != about.senderId ||
            !isRight(receipt)) {
          throw const MessageRefusedException(MessageRefusal.notValid);
        }
        if (about.senderId == (await _signer.identity()).deviceId) {
          return _takeOwnReceipt(answer);
        }
        if (!await _receipts.maySay(envelope, receipt)) {
          throw const MessageRefusedException(MessageRefusal.notAllowed);
        }
        _checkFrame(envelope);
        await _checkAuthor(answer);
        // The other device has the message, also when nobody keeps the proof.
        await _keepReceipt(answer, receipt);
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

  /// The device [deviceId] has the [receipt] now. When it is the writer of the
  /// message, this phone forgets which other phone had it.
  Future<void> receiptArrived(
    SignedMessage receipt, {
    required String deviceId,
  }) async {
    final (:envelope, payload: _) = receipt;
    if (envelope.addressee == deviceId && _receiptIn(receipt).isWordOfPhone) {
      await _store.removeInbound(
        keyId: envelope.signature.keyId,
        messageId: envelope.messageId,
      );
    }
  }

  Future<void> _takeReceipt(SignedMessage message) async {
    final (:envelope, payload: _) = message;
    final receipt = _receiptIn(message);
    final writer = envelope.addressee;
    if (writer == (await _signer.identity()).deviceId) {
      return _takeOwnReceipt(message);
    }
    final mayComeHere =
        writer != null &&
        writer != envelope.senderId &&
        await _receipts.maySay(envelope, receipt) &&
        // The word of a phone goes from that phone to a carrier, and from there
        // to the writer. Nobody else needs to know who was near whom. What the
        // centre says may travel over every phone.
        (!receipt.isWordOfPhone || envelope.hopsMade <= 1);
    if (!mayComeHere) {
      throw const MessageRefusedException(MessageRefusal.notAllowed);
    }
    _checkFrame(envelope);
    if (receipt.isWordOfPhone &&
        !await _store.hasInboundOf(writer, messageId: receipt.messageId)) {
      throw const MessageRefusedException(MessageRefusal.notNeeded);
    }
    await _checkAuthor(message);
    final refusal = await _keepReceipt(message, receipt);
    if (refusal != null) throw MessageRefusedException(refusal);
  }

  /// For the writer of the message. Returns why it is not here now, or null.
  ///
  /// Of the centre, only the latest word stays. Then nobody needs to know any more
  /// which phones had the message.
  Future<MessageRefusal?> _keepReceipt(
    SignedMessage message,
    DeliveryReceipt receipt,
  ) {
    final inbound = _draftOf(message, ReceiptState.relayed);
    final now = _clock().toUtc();
    final writer = message.envelope.addressee!;
    return _store.database.transaction(() async {
      final again = await _store.storeAgain(inbound, now);
      if (again == InboundOutcome.alreadyHere) return null;
      final here = await _store.carriedReceipts(
        messageId: receipt.messageId,
        authorId: writer,
      );
      final saysMore = receipt.isWordOfPhone
          ? here.every(DeliveryReceipt.wordsOfPhones.contains) &&
                here.where((state) => state == receipt.state).length <
                    _mostReceipts
          : here.every((state) => state.canBecome(receipt.state));
      if (!saysMore) return MessageRefusal.notNeeded;
      final outcome = await _store.storeInbound(
        inbound: inbound,
        receivedAt: now,
        mostMessages: mostMessages,
      );
      switch (outcome) {
        case InboundOutcome.contradicts:
          return MessageRefusal.notValid;
        case InboundOutcome.noRoom:
          return MessageRefusal.full;
        case InboundOutcome.stored || InboundOutcome.alreadyHere:
          if (!receipt.isWordOfPhone) {
            await _store.removeOlderReceipts(
              messageId: receipt.messageId,
              authorId: writer,
              exceptMessageId: inbound.messageId,
            );
          }
          return null;
      }
    });
  }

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
        _isLocked(envelope.payloadType, payload) &&
        envelope.hasRightAudience &&
        // No device can prove more yet, see [nobodyIsRegistered].
        envelope.claimedTrustLevel == SenderTrustLevel.guest &&
        envelope.senderId != (await _signer.identity()).deviceId;
    if (!mayComeHere) {
      throw const MessageRefusedException(MessageRefusal.notAllowed);
    }
    _checkFrame(envelope);
    await _checkAuthor(message);
  }

  /// Of a file, its size and the hashes of its pieces can be read. They say
  /// nothing about what it shows.
  static bool _isLocked(String payloadType, Object payload) {
    if (payloadType != PayloadType.attachmentAdded) return payload is String;
    try {
      AttachedFile.fromPayload(payload);
      return true;
    } on FormatException {
      return false;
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

  /// Last, because a signature takes the most time. A message that is here was
  /// checked when it came for the first time.
  Future<void> _checkAuthor(SignedMessage message) async {
    final (:envelope, :payload) = message;
    final isHere = await _store.hasSameInbound(
      _draftOf(message, ReceiptState.relayed),
    );
    if (!isHere &&
        (!envelope.matchesPayload(payload) ||
            !await hasValidSignature(envelope))) {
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
        if (reason != MessageRefusal.notNeeded) {
          await _store.countRefusedMessage(reason.name, _clock());
        }
      } on Object {
        // Counting must not hide the reason itself.
      }
      throw MessageRefusedException(reason);
    }
  }

  static Map<String, Object?> _audienceOf(MessageEnvelope envelope) =>
      envelope.content['audience']! as Map<String, Object?>;

  /// What the message is about. The limits for each writer need it.
  static String? _incidentOf(MessageEnvelope envelope) =>
      _audienceOf(envelope)['incidentId'] as String?;

  static StoredMessageDraft _draftOf(
    SignedMessage message,
    ReceiptState state, {
    int logicalCounter = 0,
  }) {
    final (:envelope, :payload) = message;
    return StoredMessageDraft(
      envelopeId: envelope.envelopeId,
      messageId: envelope.messageId,
      schemaVersion: envelopeSchemaVersion,
      payloadType: envelope.payloadType,
      priority: envelope.priority.name,
      audienceType: _audienceOf(envelope)['type']! as String,
      audienceId: envelope.addressee ?? _incidentOf(envelope),
      hopLimit: envelope.reach,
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

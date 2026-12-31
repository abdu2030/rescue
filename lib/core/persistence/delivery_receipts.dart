import 'dart:convert';

import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/delivery_receipt.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../protocol/sender_quota.dart';
import '../security/envelope_signing.dart';
import 'audit_log.dart';
import 'repositories.dart';

const receiptLifetime = Duration(hours: 72);

/// Anybody can create keys and sign as many phones. More of them prove nothing
/// new and would only fill the storage.
const maxUnprovenReceipts = 50;

/// Refused receipts are kept as a trace of tampering, but not without end.
const maxRefusalsInLog = 20;

/// The level this phone can prove for a device, whatever the device claims.
typedef ProvenTrustLevel = Future<SenderTrustLevel> Function(String deviceId);

/// Registration does not exist yet, so nobody can prove more than a guest.
Future<SenderTrustLevel> nobodyIsRegistered(String deviceId) async =>
    SenderTrustLevel.guest;

enum ReceiptOutcome {
  accepted,
  alreadyKnown,
  malformed,

  /// About a message that this phone did not write.
  unknownMessage,
  invalidSignature,

  /// A practice receipt for a real message, or the other way round.
  exerciseMismatch,

  /// The signer may not speak for whoever the receipt is about.
  notAuthorised,
  tooMany,
}

/// The only way from a receipt to a delivery state.
class DeliveryReceipts {
  const DeliveryReceipts({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    ProvenTrustLevel provenTrustLevel = nobodyIsRegistered,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _provenTrustLevel = provenTrustLevel,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final ProvenTrustLevel _provenTrustLevel;
  final DateTime Function() _clock;

  /// Checks a receipt from outside and stores it. Nothing changes unless the
  /// result is [ReceiptOutcome.accepted].
  ///
  /// A receipt that arrives after its expiry time is still a proof. Expiry only
  /// stops phones from passing it on.
  Future<ReceiptOutcome> accept(
    Map<String, Object?> envelopeJson,
    Map<String, Object?> payload,
  ) async {
    final MessageEnvelope envelope;
    final DeliveryReceipt receipt;
    try {
      envelope = MessageEnvelope.fromJson(envelopeJson);
      receipt = DeliveryReceipt.fromPayload(payload);
    } on FormatException {
      return ReceiptOutcome.malformed;
    }
    if (envelope.payloadType != PayloadType.messageReceipt) {
      return ReceiptOutcome.malformed;
    }
    final subject = await _store.outboundByMessageId(receipt.messageId);
    if (subject == null) return ReceiptOutcome.unknownMessage;

    final ownId = (await _signer.identity()).deviceId;
    final refusal = await _refusal(envelope, receipt, payload, subject, ownId);
    final now = _clock().toUtc();
    if (refusal != null) {
      await _logRefusal(refusal, envelope, receipt, subject, ownId, now);
      return refusal;
    }

    return _store.database.transaction(() async {
      final isNew = await _store.recordReceipt(
        StoredReceipt(
          envelopeId: envelope.envelopeId,
          messageId: receipt.messageId,
          incidentId: subject.incidentId,
          state: receipt.state,
          reason: receipt.reason?.name,
          signerId: envelope.senderId,
          signedAt: envelope.createdAt,
          receivedAt: now,
          envelopeJson: canonicalizeJson(envelope.toJson()),
          payloadJson: canonicalizeJson(payload),
        ),
      );
      if (!isNew) return ReceiptOutcome.alreadyKnown;
      if (subject.incidentId case final incidentId?) {
        await AuditLog(_store).record(
          'receipt.accepted',
          actorId: ownId,
          incidentId: incidentId,
          now: now,
          references: {
            'messageId': receipt.messageId,
            'state': receipt.state.name,
            'signerId': envelope.senderId,
          },
        );
      }
      return ReceiptOutcome.accepted;
    });
  }

  /// Whether the signer may speak for whoever the receipt is about, and says so.
  Future<bool> maySay(MessageEnvelope envelope, DeliveryReceipt receipt) async {
    final minimum = receipt.minimumTrustLevel.level;
    final proven = receipt.isWordOfPhone
        ? SenderTrustLevel.guest
        : await _provenTrustLevel(envelope.senderId);
    return proven.level >= minimum &&
        envelope.claimedTrustLevel.level >= minimum;
  }

  Future<ReceiptOutcome?> _refusal(
    MessageEnvelope envelope,
    DeliveryReceipt receipt,
    Map<String, Object?> payload,
    StoredMessage subject,
    String ownId,
  ) async {
    if (!envelope.matchesPayload(payload) ||
        !await hasValidSignature(envelope)) {
      return ReceiptOutcome.invalidSignature;
    }
    final about = MessageEnvelope.fromJson(
      jsonDecode(subject.envelopeJson) as Map<String, Object?>,
    );
    if (envelope.isExercise != about.isExercise) {
      return ReceiptOutcome.exerciseMismatch;
    }
    if (envelope.addressee != about.senderId) {
      return ReceiptOutcome.notAuthorised;
    }

    if (!await maySay(envelope, receipt)) return ReceiptOutcome.notAuthorised;
    // This phone cannot carry its own message as another phone.
    if (receipt.state == ReceiptState.relayed && envelope.senderId == ownId) {
      return ReceiptOutcome.notAuthorised;
    }
    if (receipt.isWordOfPhone &&
        await _store.receiptCount(receipt.messageId, receipt.state) >=
            maxUnprovenReceipts) {
      return ReceiptOutcome.tooMany;
    }
    return null;
  }

  Future<void> _logRefusal(
    ReceiptOutcome outcome,
    MessageEnvelope envelope,
    DeliveryReceipt receipt,
    StoredMessage subject,
    String ownId,
    DateTime now,
  ) async {
    final incidentId = subject.incidentId;
    if (incidentId == null || outcome == ReceiptOutcome.tooMany) return;
    const type = 'receipt.refused';
    await _store.database.transaction(() async {
      final logged = await _store.auditEventsForIncident(incidentId);
      if (logged.where((event) => event.eventType == type).length >=
          maxRefusalsInLog) {
        return;
      }
      await AuditLog(_store).record(
        type,
        actorId: ownId,
        incidentId: incidentId,
        now: now,
        references: {
          'messageId': receipt.messageId,
          'state': receipt.state.name,
          'refusal': outcome.name,
          // Without a valid signature the name could be anybody's.
          if (outcome != ReceiptOutcome.invalidSignature)
            'signerId': envelope.senderId,
        },
      );
    });
  }
}

/// Signs a receipt with the key of the phone or server that it speaks about.
///
/// It is addressed to the sender of [about]. The phones that carry it can read
/// that this device has the message, but not what the message says.
Future<MessageEnvelope> signReceipt(
  DeviceEnvelopeSigner signer,
  DeliveryReceipt receipt, {
  required MessageEnvelope about,
  required int logicalCounter,
  required DateTime now,
  SenderTrustLevel trustLevel = SenderTrustLevel.guest,
}) async {
  if (receipt.messageId != about.messageId) {
    throw ArgumentError.value(receipt.messageId, 'receipt', 'other message');
  }
  return signer.sign(
    EnvelopeContent(
      envelopeId: newOpaqueId('env'),
      messageId: newOpaqueId('msg'),
      createdAt: now,
      expiresAt: now.add(receiptLifetime),
      nodeId: (await signer.identity()).deviceId,
      logicalCounter: logicalCounter,
      priority: MessagePriority.values.byName(
        about.content['priority']! as String,
      ),
      trustLevel: trustLevel,
      isExercise: about.isExercise,
      audience: {'type': 'device', 'deviceId': about.senderId},
      hopLimit: SenderQuota.hops,
      payloadType: PayloadType.messageReceipt,
      payloadHash: payloadHashOf(receipt.toPayload()),
      encryption: unsealedEncryption,
    ),
  );
}

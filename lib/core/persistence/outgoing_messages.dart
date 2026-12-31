import 'dart:convert';

import '../identifiers/opaque_id.dart';
import '../protocol/canonical_json.dart';
import '../protocol/compact_form.dart';
import '../protocol/message_envelope.dart';
import '../protocol/receipt_state.dart';
import '../security/envelope_signing.dart';
import '../security/sealed_payload.dart';
import 'message_inbox.dart';
import 'repositories.dart';

/// Once a coordinator has a message, other phones need not carry it any more.
/// That a phone uploaded it is only the word of that phone.
const travellingStates = {
  ReceiptState.queued,
  ReceiptState.failed,
  ReceiptState.relayed,
  ReceiptState.uploaded,
};

/// The only way for messages out of this phone.
class OutgoingMessages {
  const OutgoingMessages({
    required DriftRescueMeshLocalStore store,
    required DeviceEnvelopeSigner signer,
    required CentreKey? centreKey,
    DateTime Function() clock = DateTime.now,
  }) : _store = store,
       _signer = signer,
       _centreKey = centreKey,
       _clock = clock;

  final DriftRescueMeshLocalStore _store;
  final DeviceEnvelopeSigner _signer;
  final CentreKey? _centreKey;
  final DateTime Function() _clock;

  /// False when nobody could open the reports of this phone. They stay here
  /// then.
  bool get canLock => _centreKey != null;

  /// A message for the next phone, or null when it may not leave any more. Own
  /// messages count this as an attempt, because the other phone may have the
  /// message from now on.
  Future<SignedMessage?> give({
    required String keyId,
    required String messageId,
  }) => _give(keyId, messageId, _passedOn);

  /// The same for the server of the coordination centre. It is the goal, so the
  /// way there is no further step from phone to phone.
  Future<SignedMessage?> giveToCentre({
    required String keyId,
    required String messageId,
  }) => _give(keyId, messageId, _unchanged);

  Future<SignedMessage?> _give(
    String keyId,
    String messageId,
    SignedMessage? Function(StoredMessage stored) copyOf,
  ) async {
    final carried = await _store.inbound(keyId: keyId, messageId: messageId);
    if (carried != null) {
      return await _store.mustStay(carried) ? null : copyOf(carried);
    }

    final own = await _own(keyId, messageId);
    if (own == null || !await _lock(own)) return null;
    return _store.database.transaction(() async {
      // It may have been cancelled or removed in the meantime.
      final latest = await _own(keyId, messageId);
      if (latest == null || !_mayLeave(latest)) return null;
      final message = copyOf(latest);
      if (message != null) await _store.recordAttempt(latest.envelopeId);
      return message;
    });
  }

  /// The other device did not say that it has the message. Another one may have
  /// it already, and that stays true.
  Future<void> failed({
    required String keyId,
    required String messageId,
    required PassOnFailure reason,
  }) async {
    final own = await _own(keyId, messageId);
    const unproven = [ReceiptState.queued, ReceiptState.failed];
    if (own == null ||
        !unproven.any((state) => state.name == own.receiptState)) {
      return;
    }
    await _store.markFailed(own.envelopeId, reason: reason, now: _clock());
  }

  /// Another device can use the same number for a message of its own.
  Future<StoredMessage?> _own(String keyId, String messageId) async {
    final message = await _store.outboundByMessageId(messageId);
    return message?.signatureKeyId == keyId ? message : null;
  }

  SignedMessage? _passedOn(StoredMessage stored) {
    final (:envelope, :payload) = messageOf(stored);
    final now = _clock();
    if (!envelope.canBePassedOn(now)) return null;
    return (envelope: envelope.passedOn(now), payload: payload);
  }

  SignedMessage? _unchanged(StoredMessage stored) {
    final message = messageOf(stored);
    final envelope = message.envelope;
    return envelope.mayLeave && _clock().isBefore(envelope.expiresAt)
        ? message
        : null;
  }

  bool _mayLeave(StoredMessage own) {
    final waitsUntil = own.nextAttemptAt;
    final now = _clock();
    return travellingStates.any((state) => state.name == own.receiptState) &&
        (waitsUntil == null ||
            !waitsUntil.isAfter(now) ||
            own.createdAt.isAfter(now));
  }

  /// Makes the locked copy when it is needed for the first time. All phones get
  /// the same one. Returns false when this phone cannot lock it.
  Future<bool> _lock(StoredMessage own) async {
    if (own.sealedEnvelopeJson != null ||
        own.payloadType == PayloadType.messageReceipt ||
        own.encryptionMode != unsealedEncryption['mode']) {
      return true;
    }
    final key = _centreKey;
    if (key == null) return false;
    final (:envelope, :payload) = messageOf(own);
    final locked = await sealFor(
      key,
      signer: _signer,
      content: {...envelope.content, 'envelopeId': newOpaqueId('env')},
      payload: payload as Map<String, Object?>,
    );
    await _store.keepSealed(
      own.envelopeId,
      envelopeJson: canonicalizeJson(locked.envelope.toJson()),
      payloadJson: jsonEncode(locked.payload),
    );
    return true;
  }
}

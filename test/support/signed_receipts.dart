import 'package:rescue/core/persistence/delivery_receipts.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';

import 'memory_secure_store.dart';

typedef SignedReceipt = ({
  Map<String, Object?> envelope,
  Map<String, Object?> payload,
});

/// Another phone or the server, with a key of its own.
class OtherDevice {
  OtherDevice({
    this.trustLevel = SenderTrustLevel.guest,
    DeviceIdentityRepository? identities,
  }) : signer = DeviceEnvelopeSigner(
         identities ??
             SecureStorageDeviceIdentityRepository(store: MemorySecureStore()),
       );

  /// What this device claims to be.
  final SenderTrustLevel trustLevel;
  final DeviceEnvelopeSigner signer;
  int _counter = 0;

  Future<String> get id async => (await signer.identity()).deviceId;

  Future<SignedReceipt> receipt(
    ReceiptState state, {
    required MessageEnvelope about,
    required DateTime at,
    RefusalReason? reason,
  }) async {
    final receipt = DeliveryReceipt(
      messageId: about.messageId,
      state: state,
      reason: reason,
    );
    final envelope = await signReceipt(
      signer,
      receipt,
      about: about,
      logicalCounter: ++_counter,
      now: at,
      trustLevel: trustLevel,
    );
    return (envelope: envelope.toJson(), payload: receipt.toPayload());
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/mesh_status/domain/phone_handshake.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';

import 'fake_secure_sessions.dart';

/// One end of a connection between two phones that proved themselves.
class PairedPhone {
  PairedPhone(this.phone, this.said, this.gave);

  /// The other phone, as this one sees it.
  final ProvenPhone phone;

  /// What this phone said, in the order in which it was sent. Without nonsense.
  final List<Map<String, Object?>> said;

  /// The numbers of the messages that it handed over.
  final List<String> gave;

  List<String> get types => [
    for (final message in said) (message['type']! as String).split('.')[1],
  ];

  int get bytes =>
      said.fold(0, (sum, message) => sum + jsonEncode(message).length);
}

/// Both phones take everything, unless told otherwise. A radio that needs time
/// for each byte has a number of [bytesPerSecond]. Another [name] gives them
/// another conversation.
Future<(PairedPhone, PairedPhone)> pairPhones({
  PhoneCapabilities first = takesAll,
  PhoneCapabilities second = takesAll,
  SupplyLevel? firstBattery,
  (DeviceIdentity, DeviceIdentity)? devices,
  int? bytesPerSecond,
  String name = '',
}) async {
  final frames = (FrameQueue(), FrameQueue());
  final a = await FakeSecureSessions(
    'a$name',
  ).open(isFirst: true, binding: const []);
  final b = await FakeSecureSessions(
    'b$name',
  ).open(isFirst: false, binding: const []);
  await b.read(await a.write(const []));
  await a.read(await b.write(const []));
  await b.read(await a.write(const []));

  PairedPhone end(
    FakeSecureSession session,
    PhoneCapabilities other, {
    SupplyLevel? battery,
    required DeviceIdentity? device,
    required FrameQueue own,
    required FrameQueue others,
  }) {
    final said = <Map<String, Object?>>[];
    final gave = <String>[];
    return PairedPhone(
      ProvenPhone(
        device:
            device ??
            DeviceIdentity.fromPublicKey(
              session.ownKey,
              createdAt: DateTime.utc(2026),
            ),
        code: '123456',
        capabilities: other,
        ownBattery: battery,
        talk: PhoneTalk(
          session: session,
          frames: own,
          send: (frame) async {
            if (bytesPerSecond != null) {
              await Future<void>.delayed(
                Duration(seconds: 1) * (frame.length / bytesPerSecond),
              );
            }
            others.add(Uint8List.fromList(frame));
            // Version, key, text, hash. See [FakeSecureSession].
            final text = frame.sublist(33, frame.length - 32);
            if (text.firstOrNull == compactStart) {
              try {
                gave.add(decodeCompact(text).envelope.messageId);
              } on FormatException {
                gave.add('nonsense');
              }
            }
            if (text.firstOrNull != 0x7b) return;
            said.add(jsonDecode(utf8.decode(text)) as Map<String, Object?>);
          },
        ),
      ),
      said,
      gave,
    );
  }

  return (
    end(
      a,
      second,
      battery: firstBattery,
      device: devices?.$2,
      own: frames.$1,
      others: frames.$2,
    ),
    end(b, first, device: devices?.$1, own: frames.$2, others: frames.$1),
  );
}

const takesAll = PhoneCapabilities.ofThisVersion(
  takes: {
    PayloadType.sosCreated,
    PayloadType.reportCreated,
    PayloadType.incidentCorrected,
    PayloadType.attachmentAdded,
    PayloadType.messageReceipt,
  },
);

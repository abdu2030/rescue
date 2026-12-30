import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/sealed_payload.dart';

import '../../support/memory_device_identities.dart';
import '../../support/open_sealed.dart';

List<int> _hex(String text) => [
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
];

void main() {
  final signer = DeviceEnvelopeSigner(MemoryDeviceIdentities());

  Future<SignedMessage> seal(
    CentreKey key,
    Map<String, Object?> payload,
  ) async {
    final nodeId = (await signer.identity()).deviceId;
    return sealFor(
      key,
      signer: signer,
      payload: payload,
      content: EnvelopeContent(
        envelopeId: 'env_1',
        messageId: 'msg_1',
        createdAt: DateTime.utc(2026, 12, 30),
        expiresAt: DateTime.utc(2027),
        nodeId: nodeId,
        logicalCounter: 1,
        priority: MessagePriority.critical,
        trustLevel: SenderTrustLevel.guest,
        isExercise: true,
        audience: const {'type': 'incident', 'incidentId': 'inc_1'},
        hopLimit: 7,
        payloadType: PayloadType.sosCreated,
        payloadHash: payloadHashOf(payload),
        encryption: unsealedEncryption,
      ).toJson(),
    );
  }

  test('encrypts like the example in RFC 9180, A.2.1', () async {
    final sealed = await hpkeSeal(
      utf8.encode('Beauty is truth, truth beauty'),
      publicKey: _hex(
        '4310ee97d88cc1f088a5576c77ab0cf5c3ac797f3d95139c6c84b5429c59662a',
      ),
      info: utf8.encode('Ode on a Grecian Urn'),
      bound: utf8.encode('Count-0'),
      ephemeralKey: await X25519().newKeyPairFromSeed(
        _hex(
          'f4ec9b33b792c372c1d2c2063507b684ef925b8c75a42dbcbf57d63ccd381600',
        ),
      ),
    );

    expect(
      sealed,
      _hex(
        '1afa08d3dec047a643885163f1180476fa7ddb54c6a8029ea33f95796bf2ac4a'
        '1c5250d8034ec2b784ba2cfd69dbdb8af406cfe3ff938e131f0def8c8b60b4db'
        '21993c62ce81883d2dd1b51a28',
      ),
    );
  });

  for (final name in ['incident-report', 'sos', 'sos-answer']) {
    test('locks the $name fixture as another program did', () async {
      final centre = await TestCentre.create();
      final file = File('docs/protocol/fixtures/$name-envelope.v1.1.json');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final expected = (
        envelope: MessageEnvelope.fromJson(
          json['envelope']! as Map<String, Object?>,
        ),
        payload: json['sealed']!,
      );
      expect(await centre.open(expected), json['payload']);

      final messageId = expected.envelope.messageId;
      final seed = hash.sha256.convert(
        utf8.encode('rescuemesh test ephemeral $messageId'),
      );
      final signingSeed = hash.sha256.convert(
        utf8.encode('${json['testKeyLabel']}'),
      );
      final locked = await sealFor(
        centre.key,
        signer: DeviceEnvelopeSigner(
          MemoryDeviceIdentities.withSeed(signingSeed.bytes),
        ),
        payload: json['payload']! as Map<String, Object?>,
        ephemeralKey: await X25519().newKeyPairFromSeed(seed.bytes),
        content: {
          ...expected.envelope.content,
          'encryption': unsealedEncryption,
        },
      );
      expect(locked.payload, expected.payload);
      expect(locked.envelope.toJson(), expected.envelope.toJson());
    });
  }

  test('only the centre can read it, and only as it was sent', () async {
    final centre = await TestCentre.create();
    const said = {'description': 'ሁለት ሰዎች', 'incidentId': 'inc_1'};
    final message = await seal(centre.key, said);

    expect(await centre.open(message), said);
    expect(await hasValidSignature(message.envelope), isTrue);
    expect(message.envelope.matchesPayload(message.payload), isTrue);
    expect(message.envelope.mayLeave, isTrue);

    final other = await TestCentre.create(label: 'another');
    expect(other.key.keyId, isNot(centre.key.keyId));
    await expectLater(other.open(message), throwsA(anything));
    // Somebody else takes the content for a message of their own.
    final stolen = MessageEnvelope(
      content: {...message.envelope.content, 'messageId': 'msg_2'},
      signature: message.envelope.signature,
    );
    await expectLater(
      centre.open((envelope: stolen, payload: message.payload)),
      throwsA(anything),
    );
  });

  test('the same words look different each time, and answers alike', () async {
    final centre = await TestCentre.create();
    Future<String> locked(String mobility) async =>
        (await seal(centre.key, {
              'changes': {'mobility': mobility},
              'incidentId': 'inc_0b7e4a1d93c25f6880e4d7b1a2c93f56',
            })).payload
            as String;

    final trapped = await locked('trapped');
    expect(await locked('trapped'), isNot(trapped));
    expect((await locked('cannotMoveHurt')).length, trapped.length);
  });
}

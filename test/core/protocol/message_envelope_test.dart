import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';

typedef _Fixture = ({
  Map<String, Object?> envelope,
  Map<String, Object?> payload,
  Object? sealed,
  String? compact,
});

/// The backend checks the same files, so both sides must agree on every byte.
_Fixture _fixture(String name) {
  final file = File('docs/protocol/fixtures/$name-envelope.v1.1.json');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return (
    envelope: json['envelope']! as Map<String, Object?>,
    payload: json['payload']! as Map<String, Object?>,
    sealed: json['sealed'],
    compact: json['compact'] as String?,
  );
}

SenderTrustLevel? _minimumTrustLevel(ReceiptState state) {
  try {
    return DeliveryReceipt(
      messageId: 'msg_1',
      state: state,
      reason: state == ReceiptState.rejected ? RefusalReason.other : null,
    ).minimumTrustLevel;
  } on ArgumentError {
    return null;
  }
}

void main() {
  final now = DateTime.utc(2026, 8, 5, 9);

  for (final name in [
    'incident-report',
    'incident-correction',
    'incident-cancellation',
    'incident-attachment',
    'sos',
    'sos-answer',
    'delivery-receipt',
    'public-alert',
  ]) {
    test('accepts the $name fixture', () async {
      final fixture = _fixture(name);
      final envelope = MessageEnvelope.fromJson(fixture.envelope);

      expect(await hasValidSignature(envelope), isTrue);
      final travels = fixture.sealed ?? fixture.payload;
      expect(envelope.matchesPayload(travels), isTrue);
      expect(envelope.matchesPayload({...fixture.payload, 'x': 1}), isFalse);
      expect(envelope.mayLeave, isTrue);
      expect(envelope.toJson(), fixture.envelope);
    });
  }

  group('relaying', () {
    test('keeps the signature valid over four phones', () async {
      var envelope = MessageEnvelope.fromJson(_fixture('sos').envelope);
      for (var phone = 1; phone <= 4; phone++) {
        envelope = MessageEnvelope.fromJson(envelope.passedOn(now).toJson());
        expect(envelope.hopsMade, phone);
        expect(await hasValidSignature(envelope), isTrue);
      }
    });

    test('stops at the limit and at the expiry time', () {
      var envelope = MessageEnvelope.fromJson(_fixture('sos').envelope);
      expect(() => envelope.passedOn(envelope.expiresAt), throwsStateError);

      for (var i = 0; i < envelope.hopLimit; i++) {
        envelope = envelope.passedOn(now);
      }
      expect(() => envelope.passedOn(now), throwsStateError);
    });

    test('rejects a count above the limit', () {
      final json = _fixture('sos').envelope;
      for (final hops in [8, -1, null, '1']) {
        expect(
          () => MessageEnvelope.fromJson({...json, 'hopsMade': hops}),
          throwsFormatException,
        );
      }
    });

    for (final change in <Map<String, Object?>>[
      {'hopLimit': 32},
      {'priority': 'low'},
      {'exercise': false},
      {'trustLevel': 4},
      {'expiresAt': '2027-08-05T08:00:00.000Z'},
    ]) {
      test('rejects a message changed on the way: $change', () async {
        final json = {..._fixture('sos').envelope, ...change};
        final envelope = MessageEnvelope.fromJson(json);
        expect(await hasValidSignature(envelope), isFalse);
      });
    }

    test('rejects a key that fits the signature of anybody', () async {
      final sos = _fixture('sos').envelope;
      final nobody = DeviceIdentity.fromPublicKey(
        List.filled(32, 0),
        createdAt: now,
      );
      // An empty signature would be right for about every third message.
      for (var number = 0; number < 12; number++) {
        final envelope = MessageEnvelope.fromJson({
          ...sos,
          'messageId': 'msg_$number',
          'logicalClock': {
            ...sos['logicalClock']! as Map,
            'nodeId': nobody.deviceId,
          },
          'signature': {
            ...sos['signature']! as Map,
            'keyId': nobody.keyId,
            'publicKey': nobody.publicKey,
            'value': base64Url.encode(List.filled(64, 0)).replaceAll('=', ''),
          },
        });
        expect(await hasValidSignature(envelope), isFalse);
      }
    });

    test('rejects a valid signature from another device', () async {
      final sos = _fixture('sos').envelope;
      final alert = _fixture('public-alert').envelope;
      for (final field in ['signature', 'logicalClock']) {
        final mixed = MessageEnvelope.fromJson({...sos, field: alert[field]});
        expect(await hasValidSignature(mixed), isFalse);
      }
    });
  });

  test('an unsealed message can not leave the phone', () {
    final json = {
      ..._fixture('sos').envelope,
      'encryption': unsealedEncryption,
    };
    final envelope = MessageEnvelope.fromJson(json);

    expect(envelope.mayLeave, isFalse);
    expect(envelope.canBePassedOn(now), isFalse);
    expect(() => envelope.passedOn(now), throwsStateError);
  });

  test('a guest may send an SOS but not an official alert', () {
    expect(SenderTrustLevel.guest.mayCreate(PayloadType.sosCreated), isTrue);
    expect(
      SenderTrustLevel.responder.mayCreate(PayloadType.publicAlertIssued),
      isFalse,
    );
    expect(
      SenderTrustLevel.organisation.mayCreate(PayloadType.publicAlertIssued),
      isTrue,
    );
    expect(SenderTrustLevel.organisation.mayCreate('unknown.v1'), isFalse);
  });

  test('a receipt names a message, a state, and who may say it', () {
    final fixture = _fixture('delivery-receipt');
    final receipt = DeliveryReceipt.fromPayload(fixture.payload);

    expect(receipt.messageId, _fixture('sos').envelope['messageId']);
    expect(receipt.state, ReceiptState.received);
    expect(receipt.toPayload(), fixture.payload);
    expect(
      {
        for (final state in ReceiptState.values)
          state.name: ?_minimumTrustLevel(state)?.level,
      },
      {
        'relayed': 0,
        'uploaded': 0,
        'received': 4,
        'acknowledged': 3,
        'verified': 3,
        'rejected': 3,
      },
    );
  });

  test('rejects an envelope with missing or wrong fields', () {
    final json = _fixture('delivery-receipt').envelope;
    for (final change in <Map<String, Object?>>[
      {'createdAt': 'today'},
      {'messageId': 1},
      {'trustLevel': 5},
      {'trustLevel': '0'},
      {'exercise': null},
      {
        'logicalClock': {'counter': 1},
      },
      {'note': 'added on the way'},
      {'createdAt': '2026-08-05T08:41:00Z'},
      {'expiresAt': json['createdAt']},
      {'priority': 'highest'},
      {
        'audience': {'type': 'device'},
      },
      {
        'audience': {'type': 'everybody'},
      },
      // Only a public message may be readable by everybody.
      {
        'encryption': {'mode': 'none'},
      },
      {
        'encryption': {'mode': 'xchacha20-poly1305', 'keyId': 'key_1'},
      },
      {
        'encryption': {'mode': sealedMode, 'keyId': 'key_1', 'recipients': []},
      },
    ]) {
      expect(
        () => MessageEnvelope.fromJson({...json, ...change}),
        throwsFormatException,
        reason: '$change',
      );
    }
  });

  test('receipt states never go back to a weaker claim', () {
    expect(ReceiptState.queued.canBecome(ReceiptState.relayed), isTrue);
    expect(ReceiptState.queued.canBecome(ReceiptState.acknowledged), isTrue);
    expect(ReceiptState.acknowledged.canBecome(ReceiptState.rejected), isTrue);
    expect(ReceiptState.received.canBecome(ReceiptState.relayed), isFalse);
    expect(ReceiptState.received.canBecome(ReceiptState.failed), isFalse);
    expect(ReceiptState.cancelled.canBecome(ReceiptState.received), isFalse);
    expect(ReceiptState.values.where((state) => state.isTerminal), [
      ReceiptState.expired,
      ReceiptState.cancelled,
      ReceiptState.rejected,
    ]);
  });

  test('canonical text refuses what languages write differently', () {
    expect(
      canonicalizeJson({
        'b': 1,
        'a': [true, null],
      }),
      '{"a":[true,null],"b":1}',
    );
    expect(() => canonicalizeJson({'latitude': 9.032}), throwsArgumentError);
    expect(
      protocolTimestamp(DateTime.utc(2026, 8, 5, 8, 0, 0, 7, 123)),
      '2026-08-05T08:00:00.007Z',
    );
  });

  group('compact form', () {
    test('reads the fixture that the backend reads too', () async {
      final fixture = _fixture('sos');
      final decoded = decodeCompact(
        base64Url.decode(base64Url.normalize(fixture.compact!)),
      );

      expect(decoded.payload, fixture.sealed);
      expect(await hasValidSignature(decoded.envelope), isTrue);
    });

    test('keeps a sealed SOS below 1 KB', () {
      final fixture = _fixture('sos');
      final envelope = MessageEnvelope.fromJson(fixture.envelope);
      final compact = encodeCompact((
        envelope: envelope,
        payload: fixture.sealed!,
      ));

      expect(compact.length, lessThan(maxCompactBytes));
      expect(compact.first, compactStart);
      expect(decodeCompact(compact).envelope.toJson(), envelope.toJson());
    });

    test('refuses damaged data and small messages that unpack huge', () {
      final bomb = ZLibEncoder(level: 9).convert(List.filled(20 << 20, 0));
      expect(() => decodeCompact(bomb), throwsFormatException);
      expect(() => decodeCompact([1, 2, 3]), throwsFormatException);
      expect(() => decodeCompact(const []), throwsFormatException);
    });
  });
}

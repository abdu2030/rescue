import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';

const envelopeSchemaVersion = 'rescuemesh.message-envelope.v1.1';

/// The largest relay budget any phone accepts.
const maxHopLimit = 32;

/// In queue order. Priority never changes what may be claimed about delivery.
enum MessagePriority { critical, urgent, normal, low }

/// What the sender says about themself. Every receiver checks it before use.
enum SenderTrustLevel {
  guest,
  registeredCitizen,
  verifiedVolunteer,
  responder,
  organisation;

  int get level => index;

  /// Whether this level may create messages of [payloadType]. Relays apply the
  /// same rule and drop types they do not know.
  bool mayCreate(String payloadType) {
    final minimum = _minimumTrustLevels[payloadType];
    return minimum != null && level >= minimum.level;
  }
}

/// Payload families this version understands.
abstract final class PayloadType {
  static const sosCreated = 'incident.sos.created.v1';
  static const reportCreated = 'incident.report.created.v1';
  static const incidentCorrected = 'incident.corrected.v1';
  static const incidentCancelled = 'incident.cancelled.v1';
  static const messageReceipt = 'message.receipt.v1';
  static const publicAlertIssued = 'public.alert.issued.v1';
}

const _minimumTrustLevels = <String, SenderTrustLevel>{
  PayloadType.sosCreated: SenderTrustLevel.guest,
  PayloadType.reportCreated: SenderTrustLevel.guest,
  PayloadType.incidentCorrected: SenderTrustLevel.guest,
  PayloadType.incidentCancelled: SenderTrustLevel.guest,
  // Most receipts need more. That depends on what they say.
  PayloadType.messageReceipt: SenderTrustLevel.guest,
  PayloadType.publicAlertIssued: SenderTrustLevel.organisation,
};

/// Everything the creator of a message signs.
class EnvelopeContent {
  const EnvelopeContent({
    required this.envelopeId,
    required this.messageId,
    required this.createdAt,
    required this.expiresAt,
    required this.nodeId,
    required this.logicalCounter,
    required this.priority,
    required this.trustLevel,
    required this.isExercise,
    required this.audience,
    required this.hopLimit,
    required this.payloadType,
    required this.payloadHash,
    required this.encryption,
  });

  final String envelopeId;
  final String messageId;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String nodeId;
  final int logicalCounter;
  final MessagePriority priority;
  final SenderTrustLevel trustLevel;

  /// Keeps practice messages apart from real ones, on every phone they reach.
  final bool isExercise;
  final Map<String, Object?> audience;

  /// Relay budget set once by the creator. Relays count in
  /// [MessageEnvelope.hopsMade] instead of lowering it.
  final int hopLimit;
  final String payloadType;
  final String payloadHash;
  final Map<String, Object?> encryption;

  Map<String, Object?> toJson() => {
    'schemaVersion': envelopeSchemaVersion,
    'envelopeId': envelopeId,
    'messageId': messageId,
    'createdAt': protocolTimestamp(createdAt),
    'expiresAt': protocolTimestamp(expiresAt),
    'logicalClock': {'nodeId': nodeId, 'counter': logicalCounter},
    'priority': priority.name,
    'trustLevel': trustLevel.level,
    'exercise': isExercise,
    'audience': audience,
    'hopLimit': hopLimit,
    'payloadType': payloadType,
    'payloadHash': {
      'algorithm': 'sha-256',
      'canonicalization': 'json-c14n-v1',
      'value': payloadHash,
    },
    'encryption': encryption,
  };
}

class EnvelopeSignature {
  const EnvelopeSignature({
    required this.keyId,
    required this.publicKey,
    required this.value,
  });

  factory EnvelopeSignature.fromJson(Object? json) {
    if (json case {
      'algorithm': 'ed25519',
      'keyId': final String keyId,
      'publicKey': final String publicKey,
      'value': final String value,
    } when json.length == 4) {
      return EnvelopeSignature(
        keyId: keyId,
        publicKey: publicKey,
        value: value,
      );
    }
    throw const FormatException('The envelope signature is malformed.');
  }

  final String keyId;

  /// Unpadded base64url. It lets a phone that has never met the sender check the
  /// message, because the sender's id is derived from this key.
  final String publicKey;
  final String value;

  Map<String, Object?> toJson() => {
    'algorithm': 'ed25519',
    'keyId': keyId,
    'publicKey': publicKey,
    'value': value,
  };
}

/// A signed message as it is stored and passed from phone to phone.
class MessageEnvelope {
  const MessageEnvelope({
    required this.content,
    required this.signature,
    this.hopsMade = 0,
  });

  /// Throws [FormatException] when a part that this phone relies on is not valid.
  /// Anybody can sign nonsense with a key of their own.
  factory MessageEnvelope.fromJson(Map<String, Object?> json) {
    final content = {...json}
      ..remove('signature')
      ..remove('hopsMade');
    final hopLimit = json['hopLimit'];
    final hopsMade = json['hopsMade'];
    if (json['schemaVersion'] != envelopeSchemaVersion) {
      throw const FormatException('The envelope version is not supported.');
    }
    if (hopLimit is! int || hopLimit < 0 || hopLimit > maxHopLimit) {
      throw const FormatException('The hop limit is out of range.');
    }
    if (hopsMade is! int || hopsMade < 0 || hopsMade > hopLimit) {
      throw const FormatException('The hop count is above its signed limit.');
    }
    for (final field in ['createdAt', 'expiresAt']) {
      if (DateTime.tryParse('${json[field]}')?.isUtc != true) {
        throw FormatException('The time in $field is not valid.');
      }
    }
    final trustLevel = json['trustLevel'];
    if (json
        case {
          'envelopeId': String _,
          'messageId': String _,
          'payloadType': String _,
          'exercise': bool _,
          'logicalClock': {'nodeId': String _},
        }
        when trustLevel is int &&
            trustLevel >= 0 &&
            trustLevel < SenderTrustLevel.values.length) {
      // Complete.
    } else {
      throw const FormatException('The envelope is malformed.');
    }
    return MessageEnvelope(
      content: content,
      signature: EnvelopeSignature.fromJson(json['signature']),
      hopsMade: hopsMade,
    );
  }

  /// The signed part, exactly as the creator wrote it. A field added on the way
  /// lands here too, so it breaks the signature.
  final Map<String, Object?> content;
  final EnvelopeSignature signature;

  /// How often this copy was passed on. Not signed, because every relay raises
  /// it.
  final int hopsMade;

  int get hopLimit => content['hopLimit']! as int;

  String get envelopeId => content['envelopeId']! as String;

  String get messageId => content['messageId']! as String;

  String get payloadType => content['payloadType']! as String;

  bool get isExercise => content['exercise']! as bool;

  /// The device that wrote the message. Only true if the signature is valid.
  String get senderId => (content['logicalClock']! as Map)['nodeId'] as String;

  /// What the sender claims to be. Nothing proves it here.
  SenderTrustLevel get claimedTrustLevel =>
      SenderTrustLevel.values[content['trustLevel']! as int];

  DateTime get createdAt => DateTime.parse(content['createdAt']! as String);

  DateTime get expiresAt => DateTime.parse(content['expiresAt']! as String);

  List<int> get signingInput => signingInputFor(content);

  /// Unsealed messages are still readable, so they stay on the phone that wrote
  /// them.
  bool get isSealed {
    final encryption = content['encryption'];
    return encryption is Map &&
        encryption['mode'] != unsealedEncryption['mode'];
  }

  bool canBePassedOn(DateTime now) =>
      isSealed && hopsMade < hopLimit && now.isBefore(expiresAt);

  bool matchesPayload(Map<String, Object?> payload) {
    final hash = content['payloadHash'];
    return hash is Map && hash['value'] == payloadHashOf(payload);
  }

  /// The copy handed to the next phone. The signature stays valid.
  MessageEnvelope passedOn(DateTime now) {
    if (!canBePassedOn(now)) {
      throw StateError('This message must not be passed on.');
    }
    return MessageEnvelope(
      content: content,
      signature: signature,
      hopsMade: hopsMade + 1,
    );
  }

  Map<String, Object?> toJson() => {
    ...content,
    'signature': signature.toJson(),
    'hopsMade': hopsMade,
  };
}

/// Marks a private message that is not yet encrypted for its recipients. It may
/// only exist in the encrypted outbox of the phone that created it.
const unsealedEncryption = <String, Object?>{'mode': 'unsealed'};

List<int> signingInputFor(Map<String, Object?> content) =>
    utf8.encode(canonicalizeJson(content));

/// Content fingerprint: unpadded base64url SHA-256 of the canonical payload.
String payloadHashOf(Map<String, Object?> payload) => base64Url
    .encode(sha256.convert(utf8.encode(canonicalizeJson(payload))).bytes)
    .replaceAll('=', '');

/// UTC with exactly three decimals, the only time format the protocol accepts.
String protocolTimestamp(DateTime time) => DateTime.fromMillisecondsSinceEpoch(
  time.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

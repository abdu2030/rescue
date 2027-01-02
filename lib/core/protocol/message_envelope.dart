import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';
import 'sender_quota.dart';
import 'unknown_time.dart';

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

  /// Describes one locked file of an incident. The file itself travels in pieces,
  /// see `AttachedFile`.
  static const attachmentAdded = 'incident.attachment.added.v1';
  static const messageReceipt = 'message.receipt.v1';

  /// From the server for everybody. See `docs/protocol/public-records-v1.md`.
  static const publicAlertIssued = 'public.alert.issued.v1';
  static const deviceRevoked = 'device.revoked.v1';
  static const emergencyNumbers = 'emergency.numbers.published.v1';
  static const serviceSettings = 'service.settings.published.v1';
  static const dropPoint = 'courier.drop-point.published.v1';
  static const place = 'place.published.v1';
  static const download = 'download.published.v1';
  static const serverKeys = 'server.keys.published.v1';

  /// For an organisation, and only over its server. See
  /// `docs/protocol/synchronisation-v1.md`.
  static const availabilityChanged = 'member.availability.changed.v1';
  static const assignmentChanged = 'assignment.changed.v1';
  static const incidentChanged = 'incident.changed.v1';
}

const _minimumTrustLevels = <String, SenderTrustLevel>{
  PayloadType.sosCreated: SenderTrustLevel.guest,
  PayloadType.reportCreated: SenderTrustLevel.guest,
  PayloadType.incidentCorrected: SenderTrustLevel.guest,
  PayloadType.incidentCancelled: SenderTrustLevel.guest,
  PayloadType.attachmentAdded: SenderTrustLevel.guest,
  // Most receipts need more. That depends on what they say.
  PayloadType.messageReceipt: SenderTrustLevel.guest,
  PayloadType.publicAlertIssued: SenderTrustLevel.organisation,
  PayloadType.deviceRevoked: SenderTrustLevel.organisation,
  PayloadType.emergencyNumbers: SenderTrustLevel.organisation,
  PayloadType.serviceSettings: SenderTrustLevel.organisation,
  PayloadType.dropPoint: SenderTrustLevel.organisation,
  PayloadType.place: SenderTrustLevel.organisation,
  PayloadType.download: SenderTrustLevel.organisation,
  PayloadType.serverKeys: SenderTrustLevel.organisation,
  PayloadType.availabilityChanged: SenderTrustLevel.verifiedVolunteer,
  PayloadType.assignmentChanged: SenderTrustLevel.responder,
  PayloadType.incidentChanged: SenderTrustLevel.verifiedVolunteer,
};

/// Who each kind of message is for. Nobody else gets one, whatever its writer
/// says.
const _audiences = <String, String>{
  PayloadType.sosCreated: 'incident',
  PayloadType.reportCreated: 'incident',
  PayloadType.incidentCorrected: 'incident',
  PayloadType.incidentCancelled: 'incident',
  PayloadType.attachmentAdded: 'incident',
  PayloadType.messageReceipt: 'device',
  PayloadType.publicAlertIssued: 'public',
  PayloadType.deviceRevoked: 'public',
  PayloadType.emergencyNumbers: 'public',
  PayloadType.serviceSettings: 'public',
  PayloadType.dropPoint: 'public',
  PayloadType.place: 'public',
  PayloadType.download: 'public',
  PayloadType.serverKeys: 'public',
  PayloadType.availabilityChanged: 'organisation',
  PayloadType.assignmentChanged: 'organisation',
  PayloadType.incidentChanged: 'organisation',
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
    'payloadHash': payloadHashJson(payloadHash),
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

  /// Throws [FormatException] when the envelope is not exactly what the protocol
  /// allows. Anybody can sign nonsense with a key of their own.
  factory MessageEnvelope.fromJson(Map<String, Object?> json) {
    final content = {...json}
      ..remove('signature')
      ..remove('hopsMade');
    final hopLimit = json['hopLimit'];
    final hopsMade = json['hopsMade'];
    if (json['schemaVersion'] != envelopeSchemaVersion) {
      throw const FormatException('The envelope version is not supported.');
    }
    if (json.length != _fields.length || !json.keys.every(_fields.contains)) {
      throw const FormatException('The envelope has other fields.');
    }
    if (hopLimit is! int || hopLimit < 0 || hopLimit > maxHopLimit) {
      throw const FormatException('The hop limit is out of range.');
    }
    if (hopsMade is! int || hopsMade < 0 || hopsMade > hopLimit) {
      throw const FormatException('The hop count is above its signed limit.');
    }
    if (!_isAfter(json['expiresAt'], json['createdAt'])) {
      throw const FormatException('The times are not valid.');
    }
    final trustLevel = json['trustLevel'];
    if (json
        case {
          'envelopeId': String _,
          'messageId': String _,
          'payloadType': String _,
          'exercise': bool _,
          'logicalClock': {'nodeId': String _, 'counter': final int counter},
          'payloadHash': {
            'algorithm': 'sha-256',
            'canonicalization': 'json-c14n-v1',
            'value': String _,
          },
          'audience': final Map<String, Object?> audience,
          'encryption': final Map<String, Object?> encryption,
        }
        when trustLevel is int &&
            trustLevel >= 0 &&
            trustLevel < SenderTrustLevel.values.length &&
            counter >= 0 &&
            MessagePriority.values.asNameMap().containsKey(json['priority']) &&
            _isAudience(audience) &&
            _isEncryption(encryption, audience)) {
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

  static const _fields = {
    'schemaVersion',
    'envelopeId',
    'messageId',
    'createdAt',
    'expiresAt',
    'logicalClock',
    'priority',
    'trustLevel',
    'exercise',
    'audience',
    'hopLimit',
    'payloadType',
    'payloadHash',
    'encryption',
    'signature',
    'hopsMade',
  };

  static bool _isAfter(Object? later, Object? earlier) {
    final (end, start) = (
      readProtocolTimestamp(later),
      readProtocolTimestamp(earlier),
    );
    return end != null && start != null && end.isAfter(start);
  }

  static bool _isAudience(Map<String, Object?> audience) =>
      switch (audience['type']) {
        'public' || 'guest' => true,
        'organisation' => audience['organisationId'] is String,
        'incident' => audience['incidentId'] is String,
        'device' => audience['deviceId'] is String,
        _ => false,
      };

  static bool _isEncryption(
    Map<String, Object?> encryption,
    Map<String, Object?> audience,
  ) => switch (encryption) {
    {'mode': 'none'} => audience['type'] == 'public',
    {'mode': 'unsealed'} => true,
    {'mode': sealedMode, 'keyId': String _, 'recipients': [_, ...]} => true,
    _ => false,
  };

  /// The signed part, exactly as the creator wrote it.
  final Map<String, Object?> content;
  final EnvelopeSignature signature;

  /// How often this copy was passed on. Not signed, because every relay raises
  /// it.
  final int hopsMade;

  int get hopLimit => content['hopLimit']! as int;

  /// Over how many phones it really travels. See [SenderQuota.hops].
  int get reach => min(hopLimit, SenderQuota.hops);

  /// Whether this copy came over as many phones as it may.
  bool get isSpent => hopsMade >= reach;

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

  /// No date ends a message from a clock that was wrong by years. The limit of
  /// phones and the time that each one keeps it do.
  DateTime get expiresAt =>
      isUnknownTime(createdAt) ? noEnd : createdAt.add(lifetime);

  /// How long it counts, as its writer signed it.
  Duration get lifetime =>
      DateTime.parse(content['expiresAt']! as String).difference(createdAt);

  List<int> get signingInput => signingInputFor(content);

  MessagePriority get priority =>
      MessagePriority.values.byName(content['priority']! as String);

  /// The device that a message is for. Null when it is for others.
  String? get addressee => switch (content['audience']) {
    {'type': 'device', 'deviceId': final String deviceId} => deviceId,
    _ => null,
  };

  /// Whether it is for those that its kind is made for.
  bool get hasRightAudience =>
      (content['audience']! as Map)['type'] == _audiences[payloadType];

  String get encryptionMode =>
      (content['encryption']! as Map)['mode'] as String;

  /// Whether another phone may get it. Everybody can read an unsealed report, so
  /// it stays on the phone that wrote it. A receipt can be read too, but it says
  /// nothing about what the message says.
  bool get mayLeave =>
      encryptionMode != unsealedEncryption['mode'] ||
      payloadType == PayloadType.messageReceipt;

  bool canBePassedOn(DateTime now) =>
      mayLeave && !isSpent && now.isBefore(expiresAt);

  /// Compares with what travels: the sealed text of a private message.
  bool matchesPayload(Object payload) {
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

/// Marks a private message that can be read. See [MessageEnvelope.mayLeave].
const unsealedEncryption = <String, Object?>{'mode': 'unsealed'};

/// HPKE, RFC 9180. The name says which algorithms are used.
const sealedMode = 'hpke-x25519-sha256-chacha20-poly1305';

List<int> signingInputFor(Map<String, Object?> content) =>
    utf8.encode(canonicalizeJson(content));

/// Content fingerprint: unpadded base64url SHA-256 of the canonical payload. For
/// a private message that is the sealed text, so that a phone which cannot read
/// it can still check it.
String payloadHashOf(Object payload) => base64Url
    .encode(sha256.convert(utf8.encode(canonicalizeJson(payload))).bytes)
    .replaceAll('=', '');

Map<String, Object?> payloadHashJson(String value) => {
  'algorithm': 'sha-256',
  'canonicalization': 'json-c14n-v1',
  'value': value,
};

/// UTC with exactly three decimals, the only time format the protocol accepts.
String protocolTimestamp(DateTime time) => DateTime.fromMillisecondsSinceEpoch(
  time.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

/// Null unless it is written as [protocolTimestamp] writes it.
DateTime? readProtocolTimestamp(Object? value) {
  final time = value is String ? DateTime.tryParse(value) : null;
  return time != null && protocolTimestamp(time) == value ? time : null;
}

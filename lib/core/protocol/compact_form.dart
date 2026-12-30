import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'canonical_json.dart';
import 'message_envelope.dart';

/// An SOS must fit into this for radio and QR, including its signature.
const maxCompactBytes = 1024;

/// The largest envelope with its payload that is read from another phone.
const maxTextEnvelopeBytes = 16 * 1024;

/// A message as it travels. The payload is the sealed text for private messages.
typedef SignedMessage = ({MessageEnvelope envelope, Object payload});

/// Zlib data always begins with it, and JSON never does.
const compactStart = 0x78;

/// What cannot be packed smaller gets a few bytes larger.
const maxPackedBytes = maxTextEnvelopeBytes + 64;

/// Zlib data of `[envelope, payload]` as canonical JSON, with a shared
/// dictionary that saves the fixed names.
List<int> encodeCompact(SignedMessage message) {
  final text = canonicalizeJson([message.envelope.toJson(), message.payload]);
  return ZLibEncoder(
    level: ZLibOption.maxLevel,
    dictionary: utf8.encode(_dictionary),
  ).convert(utf8.encode(text));
}

/// Throws [FormatException] when the data is damaged or unpacks to more than
/// [maxTextEnvelopeBytes]. The signature still has to be checked.
SignedMessage decodeCompact(List<int> bytes) {
  final unpacked = _LimitedBytes();
  ZLibDecoder(
      dictionary: utf8.encode(_dictionary),
    ).startChunkedConversion(unpacked)
    ..add(bytes)
    ..close();

  if (jsonDecode(utf8.decode(unpacked.bytes)) case [
    final Map<String, Object?> envelope,
    final Object payload,
  ]) {
    return (envelope: MessageEnvelope.fromJson(envelope), payload: payload);
  }
  throw const FormatException('The compact message is malformed.');
}

/// Stops a small message that unpacks into a huge one before it fills memory.
class _LimitedBytes extends ByteConversionSinkBase {
  final _builder = BytesBuilder(copy: false);

  List<int> get bytes => _builder.toBytes();

  @override
  void add(List<int> chunk) {
    if (_builder.length + chunk.length > maxTextEnvelopeBytes) {
      throw const FormatException('The message is too large when unpacked.');
    }
    _builder.add(chunk);
  }

  @override
  void close() {}
}

/// Part of the protocol: changing one character needs a new schema version.
const _dictionary =
    '[{"audience":{"incidentId":"inc_","type":"incident"},"createdAt":"2026-01-01T00:00:00.000Z",'
    '"encryption":{"keyId":"key_","mode":"xchacha20-poly1305","nonce":"","recipients":[{"id":"org_","type":"organisation"}]},'
    '"envelopeId":"env_","exercise":false,"expiresAt":"2026-01-01T00:00:00.000Z","hopLimit":7,"hopsMade":0,'
    '"logicalClock":{"counter":1,"nodeId":"dev_"},"messageId":"msg_",'
    '"payloadHash":{"algorithm":"sha-256","canonicalization":"json-c14n-v1","value":""},'
    '"payloadType":"incident.sos.created.v1","priority":"critical","schemaVersion":"rescuemesh.message-envelope.v1.1",'
    '"signature":{"algorithm":"ed25519","keyId":"key_dev__ed25519_","publicKey":"","value":""},"trustLevel":0},'
    '{"batteryPercent":50,"capturedAt":"2026-01-01T00:00:00.000Z","incidentId":"inc_","language":"am",'
    '"location":{"accuracyMeters":10,"capturedAt":"2026-01-01T00:00:00.000Z","latitudeE7":90,"longitudeE7":387,"source":"gps"},'
    '"reporterScope":"guest","revisionId":"rev_","revisionNumber":1}]';

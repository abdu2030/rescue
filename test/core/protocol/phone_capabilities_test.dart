import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';

void main() {
  final fixture =
      jsonDecode(
            File(
              'docs/protocol/fixtures/session-capabilities.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  final example = fixture['capabilities']! as Map<String, Object?>;

  PhoneCapabilities decode(Map<String, Object?> changes) =>
      PhoneCapabilities.decode(
        utf8.encode(canonicalizeJson({...example, ...changes})),
      );

  test('reads and writes the published example', () {
    final capabilities = decode({});
    expect(capabilities.messageVersions, {envelopeSchemaVersion});
    expect(capabilities.takes, {
      PayloadType.sosCreated,
      PayloadType.reportCreated,
      PayloadType.messageReceipt,
    });
    expect(capabilities.maxMessageBytes, 16384);
    expect(capabilities.maxChunkBytes, 262144);
    expect(capabilities.battery, SupplyLevel.low);
    expect(capabilities.space, SupplyLevel.enough);
    final hash = base64Url.encode(sha256.convert(capabilities.encode()).bytes);
    expect(hash.replaceAll('=', ''), fixture['sha256']);
  });

  test('this version does not claim to take anything over', () {
    const own = PhoneCapabilities.ofThisVersion(space: SupplyLevel.low);
    final read = PhoneCapabilities.decode(own.encode());
    expect(read.takes, isEmpty);
    expect(read.maxChunkBytes, 256 * 1024);
    expect(read.battery, isNull);
    expect(read.space, SupplyLevel.low);
    expect(read.understands(own), isTrue);
    expect(
      own.encode().length,
      lessThan(300),
      reason: 'it is sent with every connection',
    );
  });

  test('understands a later version as far as possible', () {
    final later = decode({
      'takes': ['incident.sos.created.v1', 'family.message.v3'],
      'messageVersions': [envelopeSchemaVersion, 'rescuemesh.next.v2.0'],
      'battery': 'solar',
      'somethingNew': {'a': 1},
    });
    expect(later.takes, contains('family.message.v3'));
    expect(later.battery, isNull);
    expect(later.understands(const PhoneCapabilities.ofThisVersion()), isTrue);
  });

  test('refuses what no phone would say', () {
    for (final change in <Map<String, Object?>>[
      {'type': 'session.capabilities.v2'},
      {'type': null},
      {'takes': 'everything'},
      {
        'takes': [1],
      },
      {
        'takes': ['Not a name'],
      },
      {
        'takes': ['a' * 100],
      },
      {
        'takes': [for (var i = 0; i < 33; i++) 'a.b.v$i'],
      },
      {'messageVersions': null},
      // Too small for an SOS.
      {'maxMessageBytes': 1023},
      {'maxMessageBytes': '16384'},
      {'maxChunkBytes': -1},
    ]) {
      expect(() => decode(change), throwsFormatException, reason: '$change');
    }
    for (final text in [
      <int>[],
      [255, 254],
      utf8.encode('[]'),
      utf8.encode('null'),
      utf8.encode('[' * 2000),
      utf8.encode(' ' * 2049),
    ]) {
      expect(() => PhoneCapabilities.decode(text), throwsFormatException);
    }
  });
}

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/gateway_batch.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/security/envelope_signing.dart';

import '../../support/memory_device_identities.dart';

DeviceEnvelopeSigner signerOf(Object? label) => DeviceEnvelopeSigner(
  MemoryDeviceIdentities.withSeed(sha256.convert(utf8.encode('$label')).bytes),
);

void main() {
  const folder = 'docs/protocol/fixtures';
  final example =
      jsonDecode(File('$folder/gateway-batch.v1.json').readAsStringSync())
          as Map<String, Object?>;
  final request = example['request']! as Map<String, Object?>;
  final written = request['batch']! as Map<String, Object?>;
  final answer = example['answer']! as Map<String, Object?>;
  final messages = [
    for (final text in written['messages']! as List)
      decodeCompact(base64Url.decode(base64Url.normalize(text as String))),
  ];
  final batch = GatewayBatch(written['batchId']! as String, messages);

  test('is the example that the server is tested with', () async {
    expect(messages.map((it) => it.envelope.payloadType), [
      PayloadType.sosCreated,
      PayloadType.reportCreated,
      PayloadType.attachmentAdded,
    ]);
    // The packed bytes may differ between two libraries, but not what is in them.
    expect(
      {...batch.toJson(), 'messages': null},
      {...written, 'messages': null},
    );
    final signature = await signerOf(
      example['testKeyLabel'],
    ).signatureOf(written);
    expect(signature.toJson(), request['signature']);
  });

  test('reads the receipts of the server', () async {
    final server = await signerOf(example['serverKeyLabel']).identity();
    final [forSos!, forReport!, forPhoto] = batch.readAnswer(answer);
    expect(forPhoto, isNull);
    for (final (about, receipt) in [
      (messages[0], forSos),
      (messages[1], forReport),
    ]) {
      final envelope = receipt.envelope;
      expect(envelope.senderId, server.deviceId);
      expect(envelope.addressee, about.envelope.senderId);
      expect(await hasValidSignature(envelope), isTrue);
      expect(envelope.matchesPayload(receipt.payload), isTrue);
      expect(receipt.payload, {
        'messageId': about.envelope.messageId,
        'state': 'received',
      });
    }
  });

  test('refuses what is no answer to it', () {
    final [received, second, refused] = answer['results']! as List<Object?>;
    void refuses(Map<String, Object?> changes) => expect(
      () => batch.readAnswer({...answer, ...changes}),
      throwsFormatException,
      reason: '$changes',
    );
    for (final json in [null, 'Welcome to our Wi-Fi', <Object?>[], {}]) {
      expect(() => batch.readAnswer(json), throwsFormatException);
    }
    refuses({'type': 'gateway.answer.v2'});
    refuses({'batchId': 'bat_00000000000000000000000000000000'});
    refuses({
      'results': [received, second],
    });
    for (final wrong in [
      null,
      {'outcome': 'lost'},
      {'outcome': 'received'},
      {'outcome': 'received', 'receipt': 'nonsense'},
      {'outcome': 'refused'},
    ]) {
      refuses({
        'results': [received, wrong, refused],
      });
    }
  });
}

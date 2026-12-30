import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/canonical_json.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/inventory_message.dart';
import 'package:rescue/core/security/envelope_signing.dart';

void main() {
  final fixture =
      jsonDecode(
            File(
              'docs/protocol/fixtures/session-inventory.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;

  InventoryMessage? decode(Map<String, Object?> json) =>
      InventoryMessage.decode(utf8.encode(canonicalizeJson(json)));

  test('gives the messages of the published example the same ids', () {
    final fingerprint = base64Url.decode(
      base64Url.normalize(fixture['fingerprint']! as String),
    );
    final messages = (fixture['messages']! as List)
        .cast<Map<String, Object?>>();
    String idOf(Map<String, Object?> message, List<int> fingerprint) =>
        shortIdOf(
          fingerprint: fingerprint,
          keyId: message['keyId']! as String,
          messageId: message['messageId']! as String,
        );
    final ids = [for (final message in messages) idOf(message, fingerprint)];
    expect(ids, [for (final message in messages) message['id']]);
    expect(digestOfIds(ids), fixture['digest']);
    expect(digestOfIds(ids.reversed), fixture['digest']);
    expect(partsOfIds(ids.reversed), fixture['parts']);

    // In another conversation, or signed by somebody else, it has another id.
    final first = messages.first;
    expect(idOf(first, sha256.convert(fingerprint).bytes), isNot(ids.first));
    expect(idOf({...first, 'keyId': 'key'}, fingerprint), isNot(ids.first));
  });

  test('reads and writes the conversation of the published example', () {
    final conversation = (fixture['conversation']! as List)
        .cast<Map<String, Object?>>();
    final messages = [
      for (final step in conversation)
        decode(step['message']! as Map<String, Object?>)!,
    ];
    expect(messages, [
      isA<OfferMessage>(),
      isA<ShowMessage>(),
      isA<ListMessage>(),
      isA<AskMessage>(),
      isA<AnswerMessage>(),
    ]);
    for (final (index, message) in messages.indexed) {
      final hash = base64Url.encode(sha256.convert(message.encode()).bytes);
      expect(hash.replaceAll('=', ''), conversation[index]['sha256']);
    }
  });

  test('reads and writes the texts that are rarely needed', () {
    final messages = <InventoryMessage>[];
    for (final step
        in (fixture['later']! as List).cast<Map<String, Object?>>()) {
      final message = decode(step['message']! as Map<String, Object?>)!;
      final hash = base64Url.encode(sha256.convert(message.encode()).bytes);
      expect(hash.replaceAll('=', ''), step['sha256']);
      messages.add(message);
    }
    final sos = (fixture['newSos']! as Map)['id'];
    final [offer, answer, skip] = messages;
    expect((offer as OfferMessage).first, [sos]);
    expect(((answer as AnswerMessage).id, answer.isHere), (null, false));
    expect((skip as SkipMessage).ids, [sos]);
  });

  test('an answer brings the signed receipt of the other phone', () async {
    final message = ((fixture['conversation']! as List).last as Map)['message'];
    final answer = decode((message as Map).cast())! as AnswerMessage;
    final (:envelope, :payload) = decodeCompact(answer.receipt!);
    final asked = (fixture['messages']! as List)
        .cast<Map<String, Object?>>()
        .singleWhere((message) => message['id'] == answer.id);
    expect(answer.isHere, isTrue);
    expect(payload, {'messageId': asked['messageId'], 'state': 'relayed'});
    expect(envelope.addressee, isNotNull);
    expect(asked['keyId'], contains(envelope.addressee));
    expect(envelope.matchesPayload(payload), isTrue);
    expect(await hasValidSignature(envelope), isTrue);
  });

  test('the longest list fits into one message', () {
    final ids = [
      for (var i = 0; i < InventoryMessage.mostIds; i++)
        'i${'$i'.padLeft(7, '0')}',
    ];
    const end = maxCanonicalInteger;
    final text = ListMessage(from: end, to: end, ids: ids).encode();
    expect(text.length, lessThan(InventoryMessage.maxBytes));
    expect((InventoryMessage.decode(text)! as ListMessage).ids, ids);
  });

  test('finds the few parts in which two long lists differ', () {
    String idOf(int i) =>
        shortIdOf(fingerprint: const [7], keyId: 'k', messageId: '$i');
    final ids = [for (var i = 0; i < 3000; i++) idOf(i)];
    final parts = partsOfIds(ids);
    final more = idOf(3000);
    final otherParts = partsOfIds([...ids, more]);
    final show =
        InventoryMessage.decode(ShowMessage(0, parts: parts).encode())!
            as ShowMessage;
    expect(show.parts, parts);

    expect(hasSamePart(more, parts, otherParts), isFalse);
    final compared = ids.where((id) => !hasSamePart(id, parts, otherParts));
    expect(compared, isNotEmpty);
    expect(compared.every((id) => id[0] == more[0]), isTrue);
    expect(hasSamePart(more, parts, null), isFalse);
  });

  test('ignores what a later version says', () {
    expect(decode({'type': 'session.sing.v1', 'song': 7}), isNull);
    final offer = decode({
      'type': OfferMessage.type,
      'count': 1,
      'digest': 'a' * 22,
      'mood': 'good',
    });
    expect((offer! as OfferMessage).count, 1);
  });

  test('refuses what no phone would say', () {
    const id = 'abcdefgh';
    for (final json in <Map<String, Object?>>[
      {},
      {'type': 1},
      {'type': OfferMessage.type, 'count': 0, 'digest': 'a' * 22},
      {'type': OfferMessage.type, 'count': 1, 'digest': 'a' * 21},
      {
        'type': OfferMessage.type,
        'count': 1,
        'digest': 'a' * 22,
        'first': <String>[],
      },
      // Something is here, but nobody knows what.
      {'type': AnswerMessage.type, 'here': true},
      {'type': OfferMessage.type, 'count': '1', 'digest': 'a' * 22},
      {'type': ShowMessage.type},
      {'type': ShowMessage.type, 'from': -1},
      {'type': ShowMessage.type, 'from': 0, 'parts': 'a' * 255},
      {'type': ShowMessage.type, 'from': 0, 'parts': 'ä' * 256},
      {
        'type': ListMessage.type,
        'to': 1,
        'ids': [id],
      },
      {
        'type': ListMessage.type,
        'from': 0,
        'ids': [id],
      },
      {
        'type': ListMessage.type,
        'from': 0,
        'to': 2,
        'ids': [id, id],
      },
      {'type': AskMessage.type, 'ids': <Object?>[]},
      {
        'type': AskMessage.type,
        'ids': ['short'],
      },
      {
        'type': AskMessage.type,
        'ids': [1],
      },
      {'type': AskMessage.type, 'ids': id},
      {'type': SkipMessage.type, 'ids': <Object?>[]},
      {
        'type': AskMessage.type,
        'ids': [for (var i = 0; i < 101; i++) '$i'.padLeft(8, '0')],
      },
      {'type': AnswerMessage.type, 'id': id},
      {'type': AnswerMessage.type, 'id': id, 'here': 'yes'},
      {'type': AnswerMessage.type, 'here': true},
      {'type': AnswerMessage.type, 'id': id, 'here': true, 'receipt': ''},
      {'type': AnswerMessage.type, 'id': id, 'here': true, 'receipt': 'a b'},
      {'type': AnswerMessage.type, 'id': id, 'here': true, 'receipt': 7},
    ]) {
      expect(() => decode(json), throwsFormatException, reason: '$json');
    }
    for (final text in [
      <int>[],
      [255, 254],
      utf8.encode('[]'),
      utf8.encode('[' * 2000),
      utf8.encode(' ' * (InventoryMessage.maxBytes + 1)),
    ]) {
      expect(() => InventoryMessage.decode(text), throwsFormatException);
    }
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/inventory_message.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/message_exchange.dart';
import 'package:rescue/features/mesh_status/domain/message_stock.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';

import '../../support/fake_message_stock.dart';
import '../../support/proven_pair.dart';

final _now = DateTime.utc(2026, 12, 28, 12);

List<StockItem> _numbered(String name, int count) => [
  for (var i = 0; i < count; i++) stockItem('$name $i'),
];

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  /// Lets two phones with these messages talk until nobody says anything.
  Future<(MessageExchange, MessageExchange, PairedPhone, PairedPhone)> meet(
    List<StockItem> first,
    List<StockItem> second, {
    PhoneCapabilities? secondCan,
  }) async {
    final (a, b) = secondCan == null
        ? await pairPhones()
        : await pairPhones(second: secondCan);
    final exchanges = [
      for (final (end, stock) in [(a, first), (b, second)])
        MessageExchange(
            end.phone,
            fingerprint: await end.phone.talk.fingerprint,
          )
          ..update(stock, now: _now)
          ..listen().ignore(),
    ];
    addTearDown(a.phone.talk.close);
    addTearDown(b.phone.talk.close);
    await _settle();
    return (exchanges[0], exchanges[1], a, b);
  }

  List<String> wanted(MessageExchange exchange) => [
    for (final item in exchange.wanted) item.messageId,
  ];

  test('each phone asks only for what it does not have', () async {
    final shared = _numbered('shared', 50);
    final (first, second, a, b) = await meet(
      [stockItem('sos of a'), ...shared, stockItem('report of a')],
      [...shared, stockItem('sos of b')],
    );
    expect(wanted(first), ['sos of a', 'report of a']);
    expect(wanted(second), ['sos of b']);
    expect((first.missing, second.missing), (1, 2));
    // Offer, question, list and request, once for each direction.
    expect(a.types..sort(), ['ask', 'list', 'offer', 'show']);
    expect(b.types..sort(), ['ask', 'list', 'offer', 'show']);
  });

  test('phones with the same messages need one small message each', () async {
    final same = _numbered('same', 3000);
    final (first, second, a, b) = await meet(same, same.reversed.toList());
    expect(a.types, ['offer']);
    expect(b.types, ['offer']);
    expect((first.missing, second.missing), (0, 0));
    expect(a.bytes, lessThan(100));
  });

  test('asks only for the correction of a report that it has', () async {
    final report = stockItem('r', payloadType: PayloadType.reportCreated);
    final correction = stockItem(
      'c',
      payloadType: PayloadType.incidentCorrected,
    );
    final (first, second, _, _) = await meet([report, correction], [report]);
    expect(wanted(first), ['c']);
    expect(wanted(second), isEmpty);
  });

  test('says nothing when there is nothing to give', () async {
    final (_, _, a, b) = await meet(
      [stockItem('unsealed', stays: true)],
      [stockItem('later', leavesAt: _now.add(const Duration(seconds: 1)))],
    );
    expect(a.said, isEmpty);
    expect(b.said, isEmpty);
  });

  test('does not ask for a message that it has but may not give', () async {
    final (first, second, _, _) = await meet(
      [stockItem('x')],
      [stockItem('x', stays: true)],
    );
    expect(second.missing, 0);
    expect(wanted(first), isEmpty);
  });

  test('offers only what the other phone can take', () async {
    final (first, second, _, _) = await meet(
      [
        stockItem('alert', payloadType: PayloadType.publicAlertIssued),
        stockItem('too large', bytes: 4097),
        stockItem('new form', schemaVersion: 'rescuemesh.next.v2'),
        stockItem('fits', bytes: 4096),
      ],
      [],
      secondCan: const PhoneCapabilities(
        messageVersions: {envelopeSchemaVersion},
        takes: {PayloadType.sosCreated},
        maxMessageBytes: 4096,
        maxChunkBytes: 0,
      ),
    );
    expect(wanted(first), ['fits']);
    expect(second.missing, 1);
  });

  test('two long lists that hardly differ need few words', () async {
    final shared = _numbered('shared', 3000);
    final (first, second, a, b) = await meet(
      [...shared, stockItem('sos of a'), stockItem('report of a')],
      [stockItem('sos of b'), ...shared],
    );
    expect(wanted(first), ['sos of a', 'report of a']);
    expect(wanted(second), ['sos of b']);
    // The whole list has more than 30000 bytes.
    expect(a.bytes, lessThan(3000));
    expect(b.bytes, lessThan(3000));

    // What comes later is found too, whatever the parts were before.
    final news = _numbered('news', 70);
    first.update([...news, ...shared], now: _now);
    await _settle();
    expect(second.missing, 72);
  });

  test('a phone without messages asks for as many as it can take', () async {
    final news = _numbered('news', 3000);
    final (full, empty, b, asking) = await meet(news, []);
    expect(wanted(full), [
      for (final item in news.take(MessageExchange.mostAsked)) item.messageId,
    ]);
    expect(asking.types, ['show', 'ask', 'show', 'ask']);
    expect(asking.said.first.containsKey('parts'), isFalse);

    // Some of them are here now, so it asks for the next ones.
    empty.update(news.take(150).toList(), now: _now);
    await _settle();
    expect(wanted(full), hasLength(MessageExchange.mostAsked + 150));
    expect(b.types.where((type) => type == 'list'), hasLength(4));
  });

  test('a new message is offered at once, without the whole list', () async {
    final shared = _numbered('shared', 100);
    final (first, second, a, b) = await meet(shared, shared);
    a.said.clear();
    b.said.clear();
    first.update([stockItem('new sos'), ...shared], now: _now);
    await _settle();
    expect(second.missing, 1);
    expect(wanted(first), ['new sos']);
    expect(a.types, ['offer', 'list']);
    expect((a.said.last['ids']! as List), hasLength(1));

    // The same stock once more is nothing new.
    a.said.clear();
    first.update([stockItem('new sos'), ...shared], now: _now);
    await _settle();
    expect(a.said, isEmpty);
  });

  test('does not ask again for what came from a third phone', () async {
    final (first, second, _, b) = await meet([stockItem('x')], []);
    expect(second.missing, 1);
    second.update([stockItem('x')], now: _now);
    await _settle();
    expect(second.missing, 0);
    expect(b.types.where((type) => type == 'ask'), hasLength(1));
    expect(wanted(first), ['x']);
  });

  group('turns away a phone that', () {
    /// What a phone with one message does when the other one says this.
    Future<Refusal> answerTo(List<Object> words, {int own = 1}) async {
      final (a, b) = await pairPhones();
      addTearDown(a.phone.talk.close);
      final exchange = MessageExchange(
        a.phone,
        fingerprint: await a.phone.talk.fingerprint,
      )..update(_numbered('own', own), now: _now);
      final end = exchange.listen().then<Refusal>(
        (_) => throw StateError('ended'),
        onError: (Object error) => (error as RefusedException).reason,
      );
      for (final word in words) {
        await b.phone.talk.tell(
          word is InventoryMessage ? word.encode() : utf8.encode('$word'),
        );
        await _settle();
      }
      b.phone.talk.close();
      return end.timeout(
        const Duration(seconds: 2),
        onTimeout: () => Refusal.silent,
      );
    }

    const id = 'abcdefgh';
    final offer = OfferMessage(count: 2, digest: digestOfIds(const []));

    for (final (what, words) in <(String, List<Object>)>[
      ('sends no message', ['hello']),
      ('makes its list shorter', [offer, offer]),
      (
        'asks for something that nobody offered',
        [
          const AskMessage([id]),
        ],
      ),
      ('asks beyond the end of the list', [const ShowMessage(1)]),
      (
        'asks twice for the same place',
        [const ShowMessage(0), const ShowMessage(0)],
      ),
      (
        'sends a list that nobody asked for',
        [
          const ListMessage(from: 0, to: 1, ids: [id]),
        ],
      ),
      (
        'lists more than it offered',
        [
          offer,
          const ListMessage(from: 0, to: 3, ids: [id]),
        ],
      ),
      (
        'lists more than fits between two places',
        [
          offer,
          const ListMessage(from: 0, to: 1, ids: [id, 'abcdefgi']),
        ],
      ),
      (
        'makes no progress',
        [
          offer,
          const ListMessage(from: 0, to: 1, ids: []),
          const ListMessage(from: 1, to: 1, ids: []),
        ],
      ),
    ]) {
      test(what, () async {
        expect(await answerTo(words), Refusal.otherVersion);
      });
    }

    test('floods it', () async {
      expect(
        await answerTo(['x' * (InventoryMessage.maxBytes + 1000)]),
        Refusal.notProven,
      );
    });

    test('but not one that says something new', () async {
      expect(
        await answerTo([
          '{"type":"session.sing.v1"}',
          const ShowMessage(0),
          offer,
        ]),
        Refusal.silent,
      );
    });
  });

  group('all phones together:', () {
    late FakeMessageStock stock;
    late DateTime now;
    late MessageExchanges exchanges;

    setUp(() {
      stock = FakeMessageStock();
      now = _now;
      exchanges = MessageExchanges(
        openStock: () async => stock,
        clock: () => now,
      );
    });

    testWidgets('every phone hears of a new message', (tester) async {
      final ends = <PairedPhone>[];
      for (var i = 0; i < 2; i++) {
        final (own, _) = await pairPhones();
        ends.add(own);
        exchanges.run(own.phone).ignore();
      }
      await tester.pump();
      final loads = stock.loads;
      for (var i = 0; i < 100; i++) {
        stock.add([stockItem('$i')]);
      }
      await tester.pump(const Duration(milliseconds: 100));
      for (final end in ends) {
        expect(end.said.single['count'], 100);
        end.said.clear();
      }
      expect(stock.loads - loads, 1);

      // One of them leaves.
      ends.first.phone.talk.close();
      await tester.pump();
      stock.add([stockItem('z')]);
      await tester.pump(const Duration(milliseconds: 100));
      expect([for (final end in ends) end.said.length], [0, 1]);
      exchanges.dispose();
    });

    testWidgets('offers a message when its waiting time is over', (
      tester,
    ) async {
      stock.items.add(
        stockItem('sos', leavesAt: now.add(const Duration(seconds: 10))),
      );
      final (own, _) = await pairPhones();
      exchanges.run(own.phone).ignore();
      await tester.pump(const Duration(seconds: 9));
      expect(own.said, isEmpty);
      now = now.add(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(own.types, ['offer']);
      exchanges.dispose();
    });

    testWidgets('a phone stays connected while the storage is broken', (
      tester,
    ) async {
      stock
        ..items.add(stockItem('x'))
        ..isBroken = true;
      final (own, _) = await pairPhones();
      var hasEnded = false;
      exchanges.run(own.phone).whenComplete(() => hasEnded = true).ignore();
      await tester.pump();
      expect((hasEnded, own.said.length), (false, 0));
      stock
        ..isBroken = false
        ..add(const []);
      await tester.pump(const Duration(milliseconds: 100));
      expect(own.types, ['offer']);
      own.phone.talk.close();
      await tester.pump();
      expect(hasEnded, isTrue);
      exchanges.dispose();
    });

    test('takes nothing when the storage cannot be opened', () async {
      stock.takes = const {PayloadType.sosCreated};
      expect(await exchanges.takes(), {PayloadType.sosCreated});
      final broken = MessageExchanges(
        openStock: () async => throw StateError('locked'),
        clock: () => now,
      );
      expect(await broken.takes(), isEmpty);
      exchanges.dispose();
    });
  });
}

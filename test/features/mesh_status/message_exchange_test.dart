import 'dart:async';
import 'dart:convert';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/inventory_message.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/mesh_status/domain/known_phones.dart';
import 'package:rescue/features/mesh_status/domain/fair_share.dart';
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

/// A phone that takes everything, with this much left.
PhoneCapabilities _level({SupplyLevel? battery, SupplyLevel? space}) =>
    PhoneCapabilities.ofThisVersion(
      takes: takesAll.takes,
      battery: battery,
      space: space,
    );

void main() {
  /// Lets two phones with these messages talk until nobody says anything. They
  /// never find a message that they should give, so all requests stay open.
  Future<(MessageExchange, MessageExchange, PairedPhone, PairedPhone)> meet(
    List<StockItem> first,
    List<StockItem> second, {
    PhoneCapabilities? secondCan,
    SupplyLevel? firstBattery,
  }) async {
    final (a, b) = await pairPhones(
      second: secondCan ?? takesAll,
      firstBattery: firstBattery,
    );
    final exchanges = [
      for (final (end, stock) in [(a, first), (b, second)])
        MessageExchange(
            end.phone,
            fingerprint: await end.phone.talk.fingerprint,
            openStock: () async => FakeMessageStock()..isSlow = true,
            clock: () => _now,
          )
          ..update(stock)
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
    expect(wanted(first), unorderedEquals(['sos of a', 'report of a']));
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
    expect(wanted(first), unorderedEquals(['sos of a', 'report of a']));
    expect(wanted(second), ['sos of b']);
    // The whole list has more than 30000 bytes.
    expect(a.bytes, lessThan(3000));
    expect(b.bytes, lessThan(3000));

    // What comes later is found too, whatever the parts were before.
    final news = _numbered('news', 70);
    first.update([...news, ...shared]);
    await _settle();
    expect(second.missing, 72);
  });

  test('a phone without messages asks for as many as it can take', () async {
    final news = _numbered('news', 3000);
    final (full, empty, b, asking) = await meet(news, []);
    Matcher isNewsFrom(int start) => unorderedEquals([
      for (final item in news.skip(start).take(MessageExchange.mostAsked))
        item.messageId,
    ]);
    expect(wanted(full), isNewsFrom(0));
    expect(asking.types, ['show', 'ask', 'show', 'ask']);
    expect(asking.said.first.containsKey('parts'), isFalse);

    // A third phone was faster. This one goes on with what is still missing.
    empty.update(news.take(150).toList());
    await _settle();
    expect(wanted(full), isNewsFrom(150));
    expect(b.types.where((type) => type == 'list'), hasLength(4));
  });

  test('a new message is offered at once, without the whole list', () async {
    final shared = _numbered('shared', 100);
    final (first, second, a, b) = await meet(shared, shared);
    a.said.clear();
    b.said.clear();
    first.update([stockItem('new sos'), ...shared]);
    await _settle();
    expect(second.missing, 1);
    expect(wanted(first), ['new sos']);
    expect(a.types, ['offer', 'list']);
    expect((a.said.last['ids']! as List), hasLength(1));

    // The same stock once more is nothing new.
    a.said.clear();
    first.update([stockItem('new sos'), ...shared]);
    await _settle();
    expect(a.said, isEmpty);
  });

  test('a new SOS overtakes thousands of other messages', () async {
    final old = _numbered('old', 3000);
    final (first, second, a, b) = await meet(old, []);
    expect(wanted(first), hasLength(MessageExchange.mostAsked));
    b.said.clear();
    first.update([
      stockItem('new sos', priority: MessagePriority.critical),
      ...old,
      stockItem('new report'),
    ]);
    await _settle();
    expect(wanted(first).first, 'new sos');
    expect(wanted(first), hasLength(MessageExchange.mostAsked + 1));
    // One word, although so much was asked for already.
    expect(b.types, ['ask']);
    expect(second.missing, greaterThan(MessageExchange.mostAsked));
  });

  test('the newest SOS goes first, however many there are', () async {
    final old = [
      for (var i = 0; i < 30; i++) stockItem('sos $i', priority: .critical),
    ];
    final (first, _, a, _) = await meet([...old, stockItem('report')], []);
    // Those that are named at once are the last ones that came.
    expect(a.said.first['first'], hasLength(20));
    final newest = [for (var i = 10; i < 30; i++) 'sos $i'];
    expect(wanted(first).take(20), unorderedEquals(newest));
    expect(wanted(first).last, 'report');

    first.update([...old, stockItem('new sos', priority: .critical)]);
    await _settle();
    expect(wanted(first).first, 'new sos');
  });

  test('a report goes before the news that one arrived', () async {
    final (first, _, _, _) = await meet([
      for (var i = 0; i < 9; i++)
        stockItem('receipt $i', payloadType: PayloadType.messageReceipt),
      stockItem('report'),
      stockItem('small', priority: MessagePriority.low),
    ], []);
    expect((wanted(first).first, wanted(first).last), ('report', 'small'));
  });

  for (final (what, full, own) in [
    ('the other phone', _level(battery: SupplyLevel.critical), null),
    ('this phone', _level(), SupplyLevel.critical),
    ('the space of the other phone', _level(space: .critical), null),
  ]) {
    test('gives only what matters most when $what is almost empty', () async {
      final (first, _, _, _) = await meet(
        [
          stockItem('sos', priority: MessagePriority.critical),
          stockItem('receipt', payloadType: PayloadType.messageReceipt),
          stockItem('report', priority: MessagePriority.urgent),
        ],
        [],
        secondCan: full,
        firstBattery: own,
      );
      expect(wanted(first), ['sos', 'receipt']);
    });
  }

  test('gives everything when the battery is only low', () async {
    final (first, _, _, _) = await meet(
      [stockItem('report')],
      [],
      secondCan: _level(battery: SupplyLevel.low, space: SupplyLevel.low),
      firstBattery: SupplyLevel.low,
    );
    expect(wanted(first), ['report']);
  });

  test('does not want any more what came from a third phone', () async {
    final (first, second, _, b) = await meet([
      stockItem('x'),
      stockItem('y'),
    ], []);
    expect(second.missing, 2);
    second.update([stockItem('x')]);
    await _settle();
    expect(second.missing, 1);
    expect(wanted(first), ['y']);
    // It says so only once.
    second.update([stockItem('x')]);
    await _settle();
    expect(b.types.where((type) => type == 'ask'), hasLength(1));
    expect(b.types.where((type) => type == 'skip'), hasLength(1));
  });

  test('takes what was on its way already, but only once', () async {
    final stock = FakeMessageStock();
    final (a, b) = await pairPhones();
    addTearDown(a.phone.talk.close);
    final exchange = MessageExchange(
      a.phone,
      fingerprint: await a.phone.talk.fingerprint,
      openStock: () async => stock,
      clock: () => _now,
    );
    var hasEnded = false;
    exchange.listen().whenComplete(() => hasEnded = true).ignore();
    final id = shortIdOf(
      fingerprint: await b.phone.talk.fingerprint,
      keyId: 'key',
      messageId: 'x',
    );
    await b.phone.talk.tell(
      OfferMessage(count: 1, digest: digestOfIds([id]), first: [id]).encode(),
    );
    await _settle();
    exchange.update([stockItem('x')]);
    final message = encodeCompact(unsignedMessage(stockItem('x')));
    await b.phone.talk.tell(message);
    await _settle();
    expect(a.types, containsAllInOrder(['ask', 'skip', 'answer']));
    expect(stock.taken, ['x']);
    expect(hasEnded, isFalse);
    await b.phone.talk.tell(message);
    await _settle();
    expect(stock.taken, ['x']);
    expect(hasEnded, isTrue);
  });

  group('turns away a phone that', () {
    /// What a phone with one message does when the other one says this.
    Future<Refusal> answerTo(List<Object> words, {int own = 1}) async {
      final stock = FakeMessageStock()..isSlow = true;
      final (a, b) = await pairPhones();
      addTearDown(a.phone.talk.close);
      final exchange = MessageExchange(
        a.phone,
        fingerprint: await a.phone.talk.fingerprint,
        openStock: () async => stock,
        clock: () => _now,
      )..update(_numbered('own', own));
      final end = exchange.listen().then<Refusal>(
        (_) => throw StateError('ended'),
        onError: (Object error) => (error as RefusedException).reason,
      );
      for (final word in words) {
        await b.phone.talk.tell(switch (word) {
          final InventoryMessage message => message.encode(),
          final List<int> bytes => bytes,
          _ => utf8.encode('$word'),
        });
        await _settle();
      }
      b.phone.talk.close();
      return end.timeout(
        const Duration(seconds: 2),
        onTimeout: () => Refusal.silent,
      );
    }

    const id = 'abcdefgh';
    final message = encodeCompact(unsignedMessage(stockItem('x')));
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
      (
        'does not need something that nobody offered',
        [
          const SkipMessage([id]),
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
      ('gives something that nobody asked for', [message]),
      (
        'gives something that nobody can read, and nobody asked for',
        [message.sublist(0, 40)],
      ),
      (
        'answers to something that it did not get',
        [const AnswerMessage(id, isHere: true)],
      ),
      ('cannot read what it did not get', [const AnswerMessage.unreadable()]),
      (
        'calls more messages new than there are',
        [
          OfferMessage(
            count: 1,
            digest: digestOfIds(const []),
            first: const [id, 'abcdefgi'],
          ),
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
        await answerTo(['y' * (maxPackedBytes + 1000)]),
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

  group('something that nobody can read', () {
    for (final (what, nonsense) in [
      (
        'is damaged',
        encodeCompact(unsignedMessage(stockItem('m 0'))).sublist(0, 90),
      ),
      // 15 KB on the radio.
      (
        'unpacks to 15 MB',
        ZLibEncoder(level: 9).convert(List.filled(15 << 20, 0)),
      ),
    ]) {
      test('$what, and the others still arrive', () async {
        final stock = FakeMessageStock();
        final (a, b) = await pairPhones();
        addTearDown(a.phone.talk.close);
        var hasEnded = false;
        final exchange = MessageExchange(
          a.phone,
          fingerprint: await a.phone.talk.fingerprint,
          openStock: () async => stock,
          clock: () => _now,
        );
        exchange.listen().whenComplete(() => hasEnded = true).ignore();
        final fingerprint = await b.phone.talk.fingerprint;
        final ids = [
          for (final name in ['m 0', 'm 1'])
            shortIdOf(fingerprint: fingerprint, keyId: 'key', messageId: name),
        ];
        for (final text in [
          OfferMessage(count: 2, digest: digestOfIds(ids)).encode(),
          ListMessage(from: 0, to: 2, ids: ids).encode(),
          nonsense,
          encodeCompact(unsignedMessage(stockItem('m 1'))),
        ]) {
          expect(text.length, lessThan(maxPackedBytes));
          await b.phone.talk.tell(text);
          await _settle();
        }
        expect(hasEnded, isFalse);
        expect(stock.unreadable, 1);
        expect(stock.taken, ['m 1']);
        final [bad, good] = [
          for (final word in a.said)
            if (word['type'] == AnswerMessage.type) word,
        ];
        expect(bad, {'type': AnswerMessage.type, 'here': false});
        expect((good['id'], good['here']), (ids[1], true));
      });
    }
  });

  group('handing over:', () {
    late FakeMessageStock here;
    late FakeMessageStock there;
    late PairedPhone a;
    late PairedPhone b;
    late List<MessageExchanges> both;
    late DateTime now;

    /// Two phones with these messages, until both have everything.
    Future<void> meet(
      WidgetTester tester, {
      List<StockItem> first = const [],
      List<StockItem> second = const [],
    }) async {
      here = FakeMessageStock(first);
      there = FakeMessageStock(second);
      now = _now;
      (a, b) = await pairPhones();
      both = [
        for (final stock in [here, there])
          MessageExchanges(openStock: () async => stock, clock: () => now),
      ];
      for (final (i, phone) in [a, b].indexed) {
        addTearDown(both[i].dispose);
        both[i].run(phone.phone).ignore();
      }
    }

    /// The same two phones, or another one with the first.
    Future<void> meetAgain({bool isSame = true}) async {
      final other = isSame
          ? a.phone.device
          : DeviceIdentity.fromPublicKey(List.filled(32, 9), createdAt: now);
      final devices = (b.phone.device, other);
      a.phone.talk.close();
      b.phone.talk.close();
      (a, b) = await pairPhones(devices: devices);
      both[0].run(a.phone).ignore();
      both[1].run(b.phone).ignore();
    }

    Future<void> pass(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('both get what they miss, with a receipt for each', (
      tester,
    ) async {
      final shared = _numbered('shared', 5);
      await meet(
        tester,
        first: [stockItem('sos'), ...shared, stockItem('report')],
        second: [...shared, stockItem('other')],
      );
      await pass(tester);
      expect(there.taken, unorderedEquals(['sos', 'report']));
      expect(here.taken, ['other']);
      expect(
        here.proven,
        unorderedEquals(['sos > receipt sos', 'report > receipt report']),
      );
      expect(there.proven, ['other > receipt other']);
      expect([...here.failures, ...there.failures], isEmpty);
    });

    testWidgets('one at a time, and a new SOS goes first', (tester) async {
      await meet(tester, first: _numbered('old', 3));
      final storing = there.storing = Completer<void>();
      await pass(tester);
      final before = a.gave.single;
      here.add([stockItem('new sos', priority: .critical)]);
      await pass(tester);
      expect(a.gave, [before]);

      storing.complete();
      await pass(tester);
      expect(there.taken.take(2), [before, 'new sos']);
      expect(there.taken, hasLength(4));
    });

    testWidgets('a receipt goes only to the device that it is for', (
      tester,
    ) async {
      final device = (await pairPhones()).$1.phone.device.deviceId;
      const kind = PayloadType.messageReceipt;
      await meet(
        tester,
        first: [
          stockItem('for you', payloadType: kind, onlyFor: device),
          stockItem('for others', payloadType: kind, onlyFor: 'dev_other'),
        ],
      );
      await pass(tester);
      expect(there.taken, ['for you']);
      expect(here.proven, ['for you']);
    });

    for (final priority in [MessagePriority.critical, MessagePriority.normal]) {
      testWidgets('a ${priority.name} report and its file are known before the '
          'news about them', (tester) async {
        const count = HandoverLimit.forUrgent + 5;
        await meet(
          tester,
          first: [
            for (final (kind, type) in [
              ('report', PayloadType.sosCreated),
              ('file', PayloadType.attachmentAdded),
              ('news', PayloadType.messageReceipt),
            ])
              for (var i = 0; i < count; i++)
                stockItem('$kind $i', payloadType: type, priority: priority),
          ],
        );
        await pass(tester);
        expect(there.taken.map((id) => id.split(' ').first), [
          for (final kind in ['report', 'file', 'news'])
            ...List.filled(count, kind),
        ]);
      });
    }

    testWidgets('one message that is refused does not stop the others', (
      tester,
    ) async {
      await meet(tester, first: _numbered('m', 2));
      there.isFull = true;
      await pass(tester);
      final both = unorderedEquals(['m 0', 'm 1']);
      expect(there.taken, both);
      expect(here.proven, isEmpty);
      expect(here.failures, [
        for (final id in there.taken) (id, PassOnFailure.refusedByPhone),
      ]);
      // It is not offered once more in the same conversation.
      expect(a.gave, both);

      // Nor soon to the same phone.
      there.isFull = false;
      await meetAgain();
      await pass(tester);
      expect(a.said, isEmpty);
      now = now.add(const Duration(minutes: 15));
      await meetAgain();
      await pass(tester);
      expect(there.taken.skip(2), both);
      expect(here.proven, hasLength(2));
    });

    testWidgets('a copy that may not travel on is worth another one', (
      tester,
    ) async {
      await meet(
        tester,
        first: [stockItem('x')],
        second: [stockItem('x', isSpent: true)],
      );
      // The other phone does not know that this one is no better.
      here.hopsMade = 7;
      await pass(tester);
      expect(there.taken, ['x']);
      await meetAgain();
      await pass(tester);
      expect(there.taken, ['x']);

      now = now.add(const Duration(minutes: 15));
      here.hopsMade = 2;
      await meetAgain();
      await pass(tester);
      expect(there.taken, ['x', 'x']);
      now = now.add(const Duration(hours: 9));
      await meetAgain();
      await pass(tester);
      expect(there.taken, ['x', 'x']);
    });

    testWidgets('another phone may want what one refused', (tester) async {
      await meet(tester, first: _numbered('m', 1));
      there.isFull = true;
      await pass(tester);
      there.isFull = false;
      await meetAgain(isSame: false);
      await pass(tester);
      expect(here.proven, ['m 0 > receipt m 0']);
    });

    testWidgets('one phone hands over 200 messages in a minute', (
      tester,
    ) async {
      final old = _numbered('old', 400);
      await meet(tester, first: old);
      await pass(tester);
      expect(there.taken, hasLength(MessageExchange.mostAsked));
      // Another connection does not help, and an SOS still comes through.
      await meetAgain();
      here.items.insert(0, stockItem('sos', priority: .critical));
      here.add(const []);
      await pass(tester);
      expect(there.taken.last, 'sos');
      expect(there.taken, hasLength(MessageExchange.mostAsked + 1));

      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      await pass(tester);
      expect(there.taken, hasLength(MessageExchange.mostAsked * 2 + 1));
      // Nobody waits for the next minute when the phone has left.
      a.phone.talk.close();
      b.phone.talk.close();
      await tester.pump();
    });

    testWidgets('a message that was withdrawn stays', (tester) async {
      final items = _numbered('m', 2);
      await meet(tester, first: items);
      here.items.remove(items.first);
      await pass(tester);
      expect(there.taken, ['m 1']);
    });

    for (final leaves in [true, false]) {
      testWidgets(
        'tells when the other phone ${leaves ? 'leaves' : 'stays silent'}',
        (tester) async {
          here = FakeMessageStock([stockItem('sos')]);
          (a, b) = await pairPhones();
          final exchanges = MessageExchanges(
            openStock: () async => here,
            clock: () => _now,
          );
          addTearDown(exchanges.dispose);
          Object? error;
          unawaited(
            exchanges
                .run(a.phone)
                .then<void>((_) {}, onError: (Object it) => error = it),
          );
          await tester.pump();
          final other = MessageExchange(
            b.phone,
            fingerprint: await b.phone.talk.fingerprint,
            openStock: () async => FakeMessageStock(),
            clock: () => _now,
          );
          await b.phone.talk.tell(const ShowMessage(0).encode());
          await tester.pump();
          final id = (a.said.last['ids']! as List).single as String;
          await b.phone.talk.tell(AskMessage([id]).encode());
          await tester.pump();
          expect(a.gave, ['sos']);
          expect(other.missing, 0);

          if (leaves) {
            a.phone.talk.close();
            await tester.pump();
          } else {
            await tester.pump(MessageExchange.answerLimit);
          }
          await tester.pump();
          expect((error! as RefusedException).reason, Refusal.silent);
          expect(here.failures, [('sos', PassOnFailure.connectionLost)]);
        },
      );
    }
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

    testWidgets('three phones with the same messages share the work', (
      tester,
    ) async {
      final items = _numbered('m', 60);
      final others = <PairedPhone>[];
      final all = [exchanges];
      for (var i = 0; i < 3; i++) {
        final (own, other) = await pairPhones(bytesPerSecond: 2000, name: '$i');
        others.add(other);
        all.add(
          MessageExchanges(
            openStock: () async => FakeMessageStock(items),
            clock: () => now,
          ),
        );
        exchanges.run(own.phone).ignore();
        all.last.run(other.phone).ignore();
      }
      for (var i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(stock.items, hasLength(60));
      // Only what two of them had already begun to give arrives twice.
      final gave = [for (final other in others) other.gave.length];
      expect(gave.fold(0, (sum, count) => sum + count), lessThan(75));
      expect(gave.every((count) => count > 15), isTrue, reason: '$gave');
      for (final it in all) {
        it.dispose();
      }
      for (final other in others) {
        other.phone.talk.close();
      }
      await tester.pump();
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
      stock.kinds = const {PayloadType.sosCreated};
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

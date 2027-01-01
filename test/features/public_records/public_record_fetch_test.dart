import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_records.dart';
import '../../support/no_chance.dart';

/// When a phone asks, see "How the Phone Does It" in
/// `docs/protocol/public-records-v1.md`.
void main() {
  const minute = Duration(minutes: 1);
  late RecordsOnPhone phone;
  late FakeRecordServer server;
  late InternetAccess? internet;
  late bool? isMetered;
  late bool usesLittleData;
  late int changes;
  late PublicRecordFetch fetch;

  Future<PublicRecordFetch> engine(WidgetTester tester) async {
    final fetch = PublicRecordFetch(
      openStock: () async => phone.stock,
      server: server,
      readDevice: () async =>
          DeviceReading(internet: internet, isMetered: isMetered),
      usesLittleData: () => usesLittleData,
      onChange: () => changes++,
      clock: tester.binding.clock.now,
      random: NoChance(),
    );
    addTearDown(fetch.dispose);
    return fetch;
  }

  Future<void> open(WidgetTester tester, {bool isOn = true}) async {
    phone = await RecordsOnPhone.open(tester.binding.clock.now);
    addTearDown(phone.database.close);
    server = FakeRecordServer();
    internet = InternetAccess.working;
    isMetered = false;
    usesLittleData = false;
    changes = 0;
    fetch = await engine(tester);
    if (isOn) fetch.turn(isOn: true);
  }

  testWidgets('asks when the app opens, and every 15 minutes', (tester) async {
    await open(tester);
    await tester.pump();
    expect(server.asked, [null]);
    expect(changes, 1);

    await tester.pump(minute * 14);
    expect(server.asked, hasLength(1));
    await tester.pump(minute * 2);
    expect(server.asked, [null, 'end']);

    fetch.turn(isOn: false);
    await tester.pump(minute * 60);
    expect(server.asked, hasLength(2));
  });

  testWidgets('does not ask again for what it learned a moment ago', (
    tester,
  ) async {
    await open(tester);
    await tester.pump();
    fetch
      ..turn(isOn: false)
      ..dispose();
    await tester.pump(minute * 10);

    // The app was closed and opened again.
    final next = (await engine(tester))..turn(isOn: true);
    await tester.pump();
    next.internetChanged();
    await tester.pump();
    expect(server.asked, hasLength(1));
    await tester.pump(minute * 4);
    expect(server.asked, hasLength(1));
    await tester.pump(minute * 2);
    expect(server.asked, hasLength(2));
  });

  testWidgets('a clock that was set back holds up nothing', (tester) async {
    await open(tester, isOn: false);
    await phone.stock.keepPage(recordsPage('one'), after: null);
    await phone.database.customStatement(
      "UPDATE sync_cursors SET updated_at = '2999-01-01T00:00:00.000Z'",
    );
    await fetch.workOnce();
    expect(server.asked, ['one']);
  });

  testWidgets('fetches all pages one after the other', (tester) async {
    await open(tester, isOn: false);
    server.pages.addAll([
      recordsPage(
        'one',
        changes: [await publishedAlert('alert_a')],
        startsAgain: true,
        hasMore: true,
      ),
      recordsPage(
        'two',
        changes: [await publishedAlert('alert_b')],
        hasMore: true,
      ),
      recordsPage('three'),
    ]);
    await fetch.workOnce();
    expect(server.asked, [null, 'one', 'two']);
    expect(await phone.subjects(), hasLength(2));
  });

  testWidgets('goes on where the connection broke', (tester) async {
    await open(tester);
    server.pages.addAll([
      recordsPage(
        'one',
        changes: [await publishedAlert('alert_a')],
        startsAgain: true,
        hasMore: true,
      ),
      recordsPage('two', hasMore: true),
      recordsPage('two', hasMore: true),
      recordsPage('three'),
    ]);
    await tester.pump();
    // The server said the same twice. That would go on for ever.
    expect(server.asked, [null, 'one', 'two']);
    expect((await phone.stock.bookmark())!.cursor, 'two');
    expect(await phone.subjects(), hasLength(1));

    await tester.pump(const Duration(seconds: 16));
    expect(server.asked.last, 'two');
    expect((await phone.stock.bookmark())!.isComplete, isTrue);
  });

  testWidgets('waits longer after each problem', (tester) async {
    await open(tester);
    server.problems.addAll([
      const NotFetchedException(),
      const NotFetchedException(),
      const NotFetchedException(comeAgainAfter: Duration(minutes: 3)),
    ]);
    await tester.pump();
    expect(server.asked, hasLength(1));
    // Another network, and no better one.
    fetch.internetChanged();
    await tester.pump();
    expect(server.asked, hasLength(1));
    await tester.pump(const Duration(seconds: 16));
    expect(server.asked, hasLength(2));
    await tester.pump(const Duration(seconds: 16));
    expect(server.asked, hasLength(2));
    await tester.pump(const Duration(seconds: 16));
    expect(server.asked, hasLength(3));
    await tester.pump(const Duration(seconds: 150));
    expect(server.asked, hasLength(3));
    await tester.pump(const Duration(seconds: 40));
    expect(server.asked, hasLength(4));
    expect((await phone.stock.bookmark())!.isComplete, isTrue);
  });

  testWidgets('asks at once when there is internet again', (tester) async {
    await open(tester, isOn: false);
    internet = InternetAccess.none;
    fetch.turn(isOn: true);
    await tester.pump(minute * 20);
    expect(server.asked, isEmpty);

    internet = InternetAccess.working;
    fetch.internetChanged();
    await tester.pump();
    expect(server.asked, hasLength(1));
  });

  testWidgets('asks once an hour for one page with little data', (
    tester,
  ) async {
    await open(tester, isOn: false);
    usesLittleData = true;
    isMetered = true;
    server.pages.addAll([
      recordsPage('one', hasMore: true, startsAgain: true),
      recordsPage('two', hasMore: true),
      recordsPage('three'),
    ]);
    fetch.turn(isOn: true);
    await tester.pump(minute * 30);
    fetch.internetChanged();
    await tester.pump(minute * 29);
    expect(server.asked, [null]);
    await tester.pump(minute * 2);
    expect(server.asked, [null, 'one']);

    // Somewhere else the same costs nothing.
    isMetered = false;
    fetch.internetChanged();
    await tester.pump();
    expect(server.asked, [null, 'one', 'two']);
  });

  testWidgets('follows the settings of the server, within limits', (
    tester,
  ) async {
    await open(tester, isOn: false);
    server.pages.addAll([
      recordsPage(
        'one',
        startsAgain: true,
        changes: [
          await published('settings', PayloadType.serviceSettings, {
            'recordsEveryMinutes': 1,
            'changesEveryMinutes': 30,
          }),
        ],
      ),
      recordsPage('two'),
    ]);
    fetch.turn(isOn: true);
    await tester.pump();
    expect(fetch.settings.changesEvery, minute * 30);

    final asked = server.asked.length;
    fetch.internetChanged();
    await tester.pump(minute * 4);
    expect(server.asked, hasLength(asked));
    await tester.pump(minute * 2);
    expect(server.asked, hasLength(asked + 1));
  });

  testWidgets('ends with the app', (tester) async {
    await open(tester);
    server
      ..answering = Completer()
      ..pages.add(recordsPage('one', hasMore: true, startsAgain: true));
    await tester.pump();
    fetch.dispose();
    server.answering!.complete();
    await tester.pump(minute * 60);
    expect(server.asked, [null]);
    expect(server.closed, greaterThan(0));
    expect(changes, 0);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/retry_pause.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/fake_upload.dart';
import '../../support/no_chance.dart';

void main() {
  late FakeUploadStock stock;
  late FakeCoordinationServer server;
  late InternetAccess? internet;
  late int changes;
  const critical = MessagePriority.critical;

  setUp(() {
    stock = FakeUploadStock();
    server = FakeCoordinationServer();
    internet = InternetAccess.working;
    changes = 0;
  });

  Future<ServerUploads> open(WidgetTester tester, {bool isOn = true}) async {
    final uploads = ServerUploads(
      openStock: () async => stock,
      server: server,
      readInternet: () async => internet,
      onChange: () => changes++,
      clock: tester.binding.clock.now,
      random: NoChance(),
    );
    addTearDown(uploads.dispose);
    if (isOn) uploads.turn(isOn: true);
    await tester.pump();
    return uploads;
  }

  testWidgets('hands over what is there, and what comes later', (tester) async {
    stock.add('first');
    final uploads = await open(tester);
    expect(server.asked, [
      ['first'],
    ]);
    expect(uploads.answeredAt, tester.binding.clock.now());
    expect((uploads.problem, uploads.nextTryAt), (null, null));
    // Once for the answer, and once because nothing waits any more.
    expect(changes, 2);

    stock.add('second');
    await tester.pump();
    expect(server.asked.last, ['second']);
    uploads.dispose();
    expect(server.isClosed, isTrue);
  });

  testWidgets('only while the app is open or an SOS is active', (tester) async {
    stock.add('first');
    final uploads = await open(tester, isOn: false);
    await tester.pump(const Duration(hours: 1));
    expect((server.batches.length, stock.loads), (0, 0));

    uploads.turn(isOn: true);
    await tester.pump();
    expect(server.batches, hasLength(1));
    uploads.turn(isOn: false);
    stock.add('second');
    await tester.pump(const Duration(hours: 1));
    expect(server.batches, hasLength(1));
    uploads.turn(isOn: true);
    await tester.pump();
    expect(server.batches, hasLength(2));
    uploads.dispose();
  });

  testWidgets('the most important first, and never with others', (
    tester,
  ) async {
    for (var i = 0; i < 45; i++) {
      stock.add('normal $i');
    }
    stock.add('SOS', priority: critical);
    server.answering = Completer();
    final uploads = await open(tester);
    expect(server.asked, [
      ['SOS'],
    ]);

    // Another one does not wait behind the 45.
    server.answering!.complete();
    server.answering = null;
    await tester.pump();
    expect(server.asked.map((ids) => ids.length), [1, 20, 20, 5]);
    expect(server.asked[1].first, 'normal 0');
    uploads.dispose();
  });

  testWidgets('a new SOS goes before what waits already', (tester) async {
    for (var i = 0; i < 40; i++) {
      stock.add('normal $i');
    }
    server.answering = Completer();
    final uploads = await open(tester);
    stock.add('SOS', priority: critical);
    await tester.pump();
    expect(server.batches, hasLength(1), reason: 'one after the other');
    server.answering!.complete();
    server.answering = null;
    await tester.pump();
    expect(server.asked[1], ['SOS']);
    uploads.dispose();
  });

  testWidgets('waits for the turn of a report', (tester) async {
    final now = tester.binding.clock.now();
    stock.add('later', leavesAt: now.add(const Duration(minutes: 20)));
    final uploads = await open(tester);
    await tester.pump(const Duration(minutes: 16));
    expect(server.batches, isEmpty);
    await tester.pump(const Duration(minutes: 15));
    expect(server.asked, [
      ['later'],
    ]);
    uploads.dispose();
  });

  testWidgets('leaves a silent server alone for longer each time', (
    tester,
  ) async {
    stock.add('first');
    server.problem = const ServerException(ServerProblem.noAnswer);
    final uploads = await open(tester);
    expect(uploads.problem, ServerProblem.noAnswer);
    var asked = 1;
    for (final seconds in [15, 30, 60, 120, 240, 480, 900, 900]) {
      expect(server.batches, hasLength(asked));
      expect(
        uploads.nextTryAt,
        tester.binding.clock.now().add(Duration(seconds: seconds)),
      );
      await tester.pump(Duration(seconds: seconds - 1));
      expect(server.batches, hasLength(asked), reason: '$seconds');
      await tester.pump(const Duration(seconds: 1));
      asked++;
    }
    // Nothing left this phone, so the report is as before.
    expect(stock.failures, isEmpty);

    server.problem = null;
    await tester.pump(const Duration(minutes: 15));
    expect((uploads.problem, uploads.nextTryAt), (null, null));
    expect(stock.items, isEmpty);
    // And after an answer it begins with a short pause again.
    server.problem = const ServerException(ServerProblem.noAnswer);
    stock.add('second');
    await tester.pump();
    expect(
      uploads.nextTryAt,
      tester.binding.clock.now().add(const Duration(seconds: 15)),
    );
    uploads.dispose();
  });

  testWidgets('a lost answer is asked for with the same number', (
    tester,
  ) async {
    stock.add('first');
    server.problem = const ServerException(
      ServerProblem.noAnswer,
      mayHaveArrived: true,
    );
    final uploads = await open(tester);
    expect(stock.failures, [('first', PassOnFailure.noAnswerOfServer)]);
    await tester.pump(const Duration(seconds: 15));
    final [one, two] = server.batches;
    expect(two.id, one.id);

    // With one more report it is another request.
    stock.add('second');
    server.problem = const ServerException(ServerProblem.refused);
    await tester.pump(const Duration(seconds: 30));
    expect(server.batches[2].id, isNot(one.id));
    // A server that said no does not know the number.
    server.problem = null;
    await tester.pump(const Duration(minutes: 15));
    expect(server.asked.last, ['first', 'second']);
    expect(server.batches.last.id, isNot(server.batches[2].id));
    uploads.dispose();
  });

  testWidgets('a new SOS does not wait for the end of a pause', (tester) async {
    stock.add('first');
    server.problem = const ServerException(ServerProblem.refused);
    final uploads = await open(tester);
    stock.add('second', priority: MessagePriority.urgent);
    await tester.pump();
    expect(server.batches, hasLength(1));

    stock.add('SOS', priority: critical);
    await tester.pump();
    expect(server.asked.last, ['SOS']);
    // But only once, or a server with a problem would never be left alone.
    await tester.pump(const Duration(minutes: 14));
    expect(server.batches, hasLength(2));
    uploads.dispose();
  });

  testWidgets('goes on within a minute after the internet is back', (
    tester,
  ) async {
    stock.add('first');
    internet = InternetAccess.none;
    final uploads = await open(tester);
    await tester.pump(const Duration(hours: 1));
    expect((server.batches.length, uploads.problem), (0, null));
    internet = InternetAccess.unconfirmed;
    server.problem = const ServerException(ServerProblem.refused);
    await tester.pump(const Duration(seconds: 30));
    expect(server.batches, hasLength(1));

    // The Wi-Fi network wanted a password. The pause of 15 minutes is over then.
    await tester.pump(const Duration(minutes: 1));
    expect(server.batches, hasLength(1));
    internet = InternetAccess.working;
    server.problem = null;
    await tester.pump(const Duration(seconds: 30));
    expect(server.batches, hasLength(2));
    expect(stock.items, isEmpty);
    uploads.dispose();
  });

  testWidgets('asks also when the phone says nothing about the internet', (
    tester,
  ) async {
    internet = null;
    stock.add('first');
    (await open(tester)).dispose();
    expect(server.batches, hasLength(1));
  });

  testWidgets('waits as long as a busy server says', (tester) async {
    stock.add('first');
    server.problem = const ServerException(
      ServerProblem.busy,
      comeAgainAfter: Duration(seconds: 50),
    );
    final uploads = await open(tester);
    expect(uploads.problem, isNull);
    await tester.pump(const Duration(seconds: 49));
    expect(server.batches, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    expect(server.batches, hasLength(2));

    // No server can keep a phone away for days.
    server.problem = const ServerException(
      ServerProblem.busy,
      comeAgainAfter: Duration(days: 9),
    );
    await tester.pump(const Duration(seconds: 50));
    expect(
      uploads.nextTryAt,
      tester.binding.clock.now().add(RetryPause.longest),
    );
    uploads.dispose();
  });

  testWidgets('one refused report does not stop the others', (tester) async {
    stock
      ..add('bad')
      ..add('good');
    server.refuses.add('bad');
    final uploads = await open(tester);
    expect(server.asked, [
      ['bad', 'good'],
    ]);
    expect(stock.failures, [('bad', PassOnFailure.refusedByServer)]);
    expect((uploads.problem, stock.items.single.messageId), (null, 'bad'));
    // It is offered again later.
    server.refuses.clear();
    await tester.pump(const Duration(minutes: 14));
    expect(server.batches, hasLength(1));
    await tester.pump(const Duration(minutes: 2));
    expect(server.asked.last, ['bad']);
    uploads.dispose();
  });

  testWidgets('a report that may not leave does not stop the others', (
    tester,
  ) async {
    stock
      ..add('kept', priority: critical)
      ..add('good')
      ..keeps.add('kept');
    (await open(tester)).dispose();
    expect(server.asked, [
      ['good'],
    ]);
  });

  testWidgets('does not believe an answer without a proof', (tester) async {
    stock
      ..add('first', priority: critical)
      ..add('second')
      ..doubts.addAll(['first', 'second']);
    final uploads = await open(tester);
    expect(uploads.problem, ServerProblem.notBelieved);
    expect(uploads.answeredAt, isNull);
    await tester.pump(const Duration(seconds: 11));
    expect(server.batches, hasLength(1));
    uploads.dispose();
  });

  testWidgets('one answer without a proof does not hold up the others', (
    tester,
  ) async {
    stock
      ..add('first', priority: critical)
      ..add('second')
      ..add('third')
      ..doubts.addAll(['first', 'second']);
    final uploads = await open(tester);
    await tester.pump(const Duration(seconds: 20));
    expect(server.asked, [
      ['first'],
      ['second', 'third'],
    ]);
    expect(uploads.problem, isNull);
    expect(stock.failures, isEmpty);
    // It is asked about once more later.
    await tester.pump(const Duration(minutes: 31));
    expect(server.asked.skip(2), [
      ['first'],
      ['second'],
    ]);
    uploads.dispose();
  });

  testWidgets('goes on after the storage had a problem', (tester) async {
    stock
      ..add('first')
      ..isBroken = true;
    final uploads = await open(tester);
    expect((server.batches.length, uploads.problem), (0, null));
    stock.isBroken = false;
    await tester.pump(ServerUploads.internetCheck);
    expect(server.batches, hasLength(1));
    uploads.dispose();
  });

  testWidgets('does one round while it is turned off', (tester) async {
    stock
      ..add('first')
      ..add('SOS', priority: critical);
    final uploads = await open(tester, isOn: false);
    server.problem = const ServerException(ServerProblem.noAnswer);
    await uploads.workOnce();
    final now = tester.binding.clock.now();
    expect((uploads.hasUrgent, uploads.failures), (true, 1));
    expect(uploads.nextWorkAt, now.add(const Duration(seconds: 15)));
    // It does not go on by itself.
    await tester.pump(const Duration(hours: 1));
    expect(server.batches, hasLength(1));

    server.problem = null;
    await uploads.workOnce();
    expect(stock.items, isEmpty);
    expect((uploads.hasUrgent, uploads.nextWorkAt), (false, null));
    uploads.dispose();
  });

  testWidgets('says when the next one may leave', (tester) async {
    final now = tester.binding.clock.now();
    final turn = now.add(const Duration(minutes: 5));
    stock.add('later', leavesAt: turn);
    final uploads = await open(tester, isOn: false);
    await uploads.workOnce();
    expect((server.batches.length, uploads.nextWorkAt), (0, turn));

    // A refused one does not start the closed app every few minutes.
    stock.items.clear();
    stock.add('bad');
    server.refuses.add('bad');
    await uploads.workOnce();
    expect(server.batches, hasLength(1));
    expect(uploads.nextWorkAt, now.add(const Duration(hours: 1)));
    uploads.dispose();
  });

  testWidgets('notices what another phone hands over while it is off', (
    tester,
  ) async {
    final uploads = await open(tester);
    uploads.turn(isOn: false);
    expect((uploads.nextWorkAt, changes), (null, 0));
    stock.add('SOS', priority: critical);
    await tester.pump();
    expect((uploads.hasUrgent, changes), (true, 1));
    expect(uploads.nextWorkAt, tester.binding.clock.now());
    expect(server.batches, isEmpty);
    // The next ones change nothing about that.
    stock.add('second');
    await tester.pump();
    expect(changes, 1);
    uploads.dispose();
  });

  testWidgets('goes on at once when the phone says that there is internet', (
    tester,
  ) async {
    stock.add('first');
    internet = InternetAccess.none;
    final uploads = await open(tester);
    internet = InternetAccess.working;
    uploads.internetChanged();
    await tester.pump();
    expect(server.batches, hasLength(1));
    uploads.dispose();
  });

  testWidgets('nothing happens after the app is closed', (tester) async {
    stock.add('first');
    server.answering = Completer();
    final uploads = await open(tester);
    uploads.dispose();
    server.answering!.completeError(
      const ServerException(ServerProblem.noAnswer, mayHaveArrived: true),
    );
    await tester.pump(const Duration(hours: 1));
    expect((server.batches.length, changes), (1, 0));
  });
}

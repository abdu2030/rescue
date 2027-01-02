import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue_device/device_reading.dart';

import '../../support/account_page.dart';
import '../../support/fake_sync.dart';
import '../../support/no_chance.dart';
import '../../support/ticking_clock.dart';

/// The rules in `docs/protocol/synchronisation-v1.md`, with the real storage.
void main() {
  late AccountOnPhone phone;
  late SyncStockOnPhone storage;
  late FakeSyncServer server;
  late InternetAccess? internet;
  late bool? isMetered;
  late bool usesLittleData;
  late OrganisationSync sync;

  /// Of the phone. The server has the right time.
  late Duration wrongBy;

  /// A phone on which somebody is signed in, with an organisation.
  Future<void> open(
    WidgetTester tester, {
    bool isOn = true,
    bool isSignedIn = true,
    bool ticks = false,
  }) async {
    final now = tester.binding.clock.now;
    final right = ticks ? tickingClock(now) : now;
    wrongBy = Duration.zero;
    DateTime clock() => right().add(wrongBy);
    phone = AccountOnPhone(clock: right, phoneClock: clock);
    storage = SyncStockOnPhone(clock, identities: phone.identities);
    addTearDown(storage.database.close);
    server = FakeSyncServer();
    internet = InternetAccess.working;
    isMetered = false;
    usesLittleData = false;
    if (isSignedIn) await phone.signIn();
    phone.server.calls.clear();
    sync = OrganisationSync(
      openStock: () async => storage.stock,
      server: server,
      account: await phone.keeper(),
      readDevice: () async =>
          DeviceReading(internet: internet, isMetered: isMetered),
      usesLittleData: () => usesLittleData,
      onChange: () {},
      clock: clock,
      random: NoChance(),
    );
    addTearDown(sync.dispose);
    if (isOn) sync.turn(isOn: true);
  }

  /// Gives the storage and the pretended servers the time that they need.
  Future<void> settle(WidgetTester tester, [Duration time = Duration.zero]) =>
      tester.pump(time);

  Future<CommandState> stateOf(String id) async => (await storage.stock.told(
    SyncStockOnPhone.accountId,
  )).singleWhere((command) => command.id == id).state;

  const silent = AccountException(AccountProblem.noAnswer);

  testWidgets('sends at once what was just written', (tester) async {
    await open(tester, ticks: true);
    await settle(tester);
    final id = await storage.say();
    await settle(tester);
    expect(server.received, [id]);
    expect(await stateOf(id), CommandState.received);
  });

  testWidgets('sends what waits, then fetches what is new', (tester) async {
    await open(tester, isOn: false);
    final id = await storage.say();
    server.pages['org_fire'] = [
      syncPage('one', changes: [subject('a')], hasMore: true),
      syncPage('two', changes: [subject('b')]),
    ];
    sync.turn(isOn: true);
    await settle(tester);

    expect(server.pushes, [
      [id],
    ]);
    expect(await stateOf(id), CommandState.received);
    expect(server.pulls, [('org_fire', null), ('org_fire', 'one')]);
    expect((await storage.subjects()).keys, ['a', 'b']);
    expect((sync.problem, sync.isBusy, sync.isMember), (null, false, true));
    expect(sync.nextWorkAt, isNull);

    // What the person says later goes out at once.
    final later = await storage.say(lasts: Duration.zero);
    await settle(tester);
    expect(server.pushes.last, [later]);
    // That alone is no reason to fetch again.
    expect(server.pulls, hasLength(2));

    await settle(tester, const Duration(minutes: 5));
    expect(server.pulls.last, ('org_fire', 'two'));
    expect(server.pulls, hasLength(3));
  });

  testWidgets('sends at most 20 at once, the oldest first', (tester) async {
    await open(tester, isOn: false);
    final ids = [
      for (var i = 0; i < 45; i++) await storage.say(regionId: 'region_$i'),
    ];
    sync.turn(isOn: true);
    await settle(tester);

    expect(server.pushes.map((push) => push.length), [20, 20, 5]);
    expect(server.received, ids);
  });

  testWidgets('a wrong year for a moment loses nothing that waits', (
    tester,
  ) async {
    await open(tester, isOn: false);
    await sync.workOnce();
    final id = await storage.say();
    wrongBy = const Duration(days: 400);
    await sync.updateNow();
    expect(server.received, isEmpty);
    expect(phone.server.calls, contains('authorisation'));
    wrongBy = Duration.zero;
    await sync.updateNow();
    expect(server.received, [id]);
  });

  testWidgets('works by itself only while it is turned on', (tester) async {
    await open(tester, isOn: false);
    final id = await storage.say();
    sync.internetChanged();
    await settle(tester, const Duration(hours: 2));
    expect([...server.pushes, ...server.pulls], isEmpty);

    // As when Android starts the app without a screen.
    await sync.workOnce();
    expect(server.received, [id]);
    expect(server.pulls, hasLength(1));
    await storage.say(lasts: Duration.zero);
    await settle(tester, const Duration(hours: 2));
    expect(server.pushes, hasLength(1));
  });

  testWidgets('without internet it waits, and then goes at once', (
    tester,
  ) async {
    await open(tester, isOn: false);
    internet = InternetAccess.none;
    final id = await storage.say();
    sync.turn(isOn: true);
    await settle(tester);
    expect(server.pushes, isEmpty);
    // That is no problem, as long as the person did not ask for it.
    expect((sync.problem, sync.failures), (null, 0));
    expect(sync.nextWorkAt, isNotNull);
    expect((await storage.row(id))['has_left'], 0);

    await sync.updateNow();
    expect(sync.problem, SyncProblem.noInternet);

    internet = InternetAccess.working;
    sync.internetChanged();
    await settle(tester);
    expect(server.received, [id]);
    expect((sync.problem, sync.nextWorkAt), (null, null));
  });

  testWidgets('leaves a silent server alone for longer each time', (
    tester,
  ) async {
    await open(tester, isOn: false);
    final id = await storage.say();
    server.problems.addAll([silent, silent, silent]);
    sync.turn(isOn: true);
    await settle(tester);
    final start = tester.binding.clock.now();
    expect((sync.problem, sync.failures), (SyncProblem.noAnswer, 1));
    expect(sync.nextTryAt, start.add(const Duration(seconds: 15)));
    expect(sync.nextWorkAt, sync.nextTryAt);
    // The server may have it, so it is not "only here" any more.
    expect((await storage.row(id))['has_left'], 1);
    expect(await stateOf(id), CommandState.queued);

    await settle(tester, const Duration(seconds: 14));
    expect(server.pushes, hasLength(1));
    await settle(tester, const Duration(seconds: 1));
    expect((server.pushes.length, sync.failures), (2, 2));
    await settle(tester, const Duration(seconds: 29));
    expect(server.pushes, hasLength(2));
    await settle(tester, const Duration(seconds: 1));
    expect(server.pushes, hasLength(3));

    // The person need not wait.
    await sync.updateNow();
    expect(server.pushes, [
      for (var i = 0; i < 4; i++) [id],
    ]);
    expect(await stateOf(id), CommandState.received);
    expect((sync.problem, sync.failures, sync.nextTryAt), (null, 0, null));
  });

  testWidgets('better internet ends the pause, other changes do not', (
    tester,
  ) async {
    await open(tester, isOn: false);
    internet = InternetAccess.unconfirmed;
    await storage.say();
    server.problems.addAll([silent, silent]);
    sync.turn(isOn: true);
    await settle(tester);
    sync.internetChanged();
    await settle(tester);
    expect(server.pushes, hasLength(1));

    internet = InternetAccess.working;
    sync.internetChanged();
    await settle(tester);
    expect((server.pushes.length, sync.failures), (2, 1));
  });

  testWidgets('gives a busy server the pause that it asks for', (tester) async {
    await open(tester, isOn: false);
    await storage.say();
    server.problems.add(
      const AccountException(
        AccountProblem.busy,
        comeAgainAfter: Duration(minutes: 3),
      ),
    );
    sync.turn(isOn: true);
    await settle(tester);
    expect(sync.problem, SyncProblem.busy);

    await sync.updateNow();
    internet = InternetAccess.none;
    await sync.updateNow();
    internet = InternetAccess.working;
    await sync.updateNow();
    expect(server.pushes, hasLength(1));

    await settle(tester, const Duration(minutes: 3));
    expect(server.pushes, hasLength(2));
    expect(sync.problem, isNull);
  });

  testWidgets('a broken command does not hold up the others', (tester) async {
    await open(tester, isOn: false);
    final ids = [
      for (var i = 0; i < 3; i++) await storage.say(regionId: 'region_$i'),
    ];
    server.breaks.add(ids[1]);
    sync.turn(isOn: true);
    await settle(tester);

    expect(server.pushes, [
      ids,
      for (final id in ids) [id],
    ]);
    expect(await stateOf(ids.first), CommandState.received);
    expect(await stateOf(ids[1]), CommandState.queued);
    expect(await stateOf(ids.last), CommandState.received);
    expect(sync.problem, isNull);
    final tomorrow = tester.binding.clock.now().add(const Duration(days: 1));
    expect(sync.nextWorkAt, tomorrow);

    server.breaks.clear();
    await settle(tester, const Duration(hours: 23));
    expect(server.pushes, hasLength(4));
    await settle(tester, const Duration(hours: 1, minutes: 5));
    expect(server.pushes.last, [ids[1]]);
    expect(await stateOf(ids[1]), CommandState.received);
  });

  testWidgets('tries again tomorrow when the server does not know it', (
    tester,
  ) async {
    await open(tester, isOn: false);
    final id = await storage.say();
    server.refuses[id] = CommandRefusal.notKnown;
    sync.turn(isOn: true);
    await settle(tester);
    await settle(tester, const Duration(hours: 23));
    expect(server.pushes, hasLength(1));
    expect(await stateOf(id), CommandState.queued);

    server.refuses.clear();
    await settle(tester, const Duration(hours: 1, minutes: 5));
    expect(await stateOf(id), CommandState.received);
  });

  testWidgets('asks for its rights when the server does not allow something', (
    tester,
  ) async {
    await open(tester);
    server.pages['org_fire'] = [
      syncPage('one', changes: [subject('a')]),
    ];
    await settle(tester);
    expect(await storage.subjects(), isNotEmpty);
    expect(phone.server.calls, isEmpty);

    phone.server.roles = {'org_water': 'volunteer'};
    await storage.stock.write([
      NewCommand.availability(
        accountId: SyncStockOnPhone.accountId,
        organisationId: 'org_fire',
        lasts: const Duration(hours: 4),
      ),
    ]);
    final id = (await storage.stock.waiting(
      SyncStockOnPhone.accountId,
    )).single.id;
    server.refuses[id] = CommandRefusal.notAllowed;
    await settle(tester);

    expect(await stateOf(id), CommandState.refused);
    expect(phone.server.calls, ['authorisation']);
    // What the person may not see any more is gone.
    expect(await storage.subjects(), isEmpty);
    expect(server.pulls.last, ('org_water', null));
  });

  testWidgets('deletes an organisation that does not answer any more', (
    tester,
  ) async {
    await open(tester);
    server.pages['org_fire'] = [
      syncPage('one', changes: [subject('a')]),
      null,
    ];
    await settle(tester);
    phone.server.roles = {};
    await settle(tester, const Duration(minutes: 5));

    expect(server.pulls, [('org_fire', null), ('org_fire', 'one')]);
    expect(phone.server.calls, ['authorisation']);
    expect(await storage.subjects(), isEmpty);
    expect(sync.problem, isNull);
  });

  testWidgets('asks for its rights once in an hour', (tester) async {
    await open(tester);
    for (var i = 0; i < 24; i++) {
      await settle(tester, const Duration(minutes: 5));
    }
    expect(phone.server.calls, ['authorisation', 'authorisation']);
  });

  testWidgets('does not turn in a circle with a broken server', (tester) async {
    await open(tester);
    server.pages['org_fire'] = [
      syncPage('one', hasMore: true),
      syncPage('one', hasMore: true),
      syncPage('one', hasMore: true),
    ];
    await settle(tester);
    expect(server.pulls, hasLength(2));
    expect(sync.problem, SyncProblem.notBelieved);
  });

  group('with little data', () {
    Future<void> openFor(WidgetTester tester, {required bool? metered}) async {
      await open(tester, isOn: false);
      usesLittleData = true;
      isMetered = metered;
      phone.server.roles['org_water'] = 'volunteer';
      await (await phone.keeper()).renew();
      for (final id in ['org_fire', 'org_water']) {
        server.pages[id] = [
          syncPage('1', hasMore: true),
          syncPage('2', hasMore: true),
          syncPage('3'),
        ];
      }
    }

    for (final metered in [true, null]) {
      testWidgets('mobile data ($metered) is for sending', (tester) async {
        await openFor(tester, metered: metered);
        final id = await storage.say();
        sync.turn(isOn: true);
        await settle(tester);
        await settle(tester, const Duration(hours: 2));
        expect(server.received, [id]);
        expect(server.pulls, isEmpty);

        // The person gets one page of each, and can ask for the next.
        await sync.updateNow();
        expect(server.pulls, [('org_fire', null), ('org_water', null)]);
        await sync.updateNow();
        expect(server.pulls.skip(2), [('org_fire', '1'), ('org_water', '1')]);
      });
    }

    testWidgets('Wi-Fi fetches everything', (tester) async {
      await openFor(tester, metered: false);
      sync.turn(isOn: true);
      await settle(tester);
      expect(server.pulls, hasLength(6));
    });
  });

  testWidgets('"Update now" fetches also what is fresh', (tester) async {
    await open(tester);
    await settle(tester);
    await sync.updateNow();
    expect(server.pulls, hasLength(2));
  });

  group('the person stops it', () {
    testWidgets('while it sends', (tester) async {
      await open(tester, isOn: false);
      final id = await storage.say();
      server.answering = Completer();
      sync.turn(isOn: true);
      await settle(tester);
      expect(sync.isBusy, isTrue);

      sync.stop();
      expect(sync.isBusy, isFalse);
      await settle(tester);
      expect(server.closed, 1);
      // That is no problem, and nothing is lost.
      expect((sync.problem, sync.failures), (null, 0));
      expect(await stateOf(id), CommandState.queued);
      expect(server.pulls, isEmpty);
      await settle(tester, const Duration(minutes: 4));
      expect(server.pushes, hasLength(1));

      await settle(tester, const Duration(minutes: 1));
      expect(await stateOf(id), CommandState.received);
    });

    testWidgets('between two pages, and goes on from there', (tester) async {
      await open(tester, isOn: false);
      server.pages['org_fire'] = [
        syncPage('one', changes: [subject('a')], hasMore: true),
        syncPage('two', changes: [subject('b')]),
      ];
      usesLittleData = true;
      isMetered = true;
      await sync.updateNow();
      isMetered = false;
      server.answering = Completer();
      sync.turn(isOn: true);
      await settle(tester);
      sync.stop();
      await settle(tester);
      expect((await storage.subjects()).keys, ['a']);

      await sync.updateNow();
      expect(server.pulls.map((pull) => pull.$2), [null, 'one', 'one']);
      expect((await storage.subjects()).keys, ['a', 'b']);
    });

    testWidgets('and asks for it again at once', (tester) async {
      await open(tester, isOn: false);
      final id = await storage.say();
      server.answering = Completer();
      sync.turn(isOn: true);
      await settle(tester);
      sync.stop();
      await sync.updateNow();
      expect(await stateOf(id), CommandState.received);
    });
  });

  group('somebody signs out', () {
    testWidgets('and only what they wrote stays', (tester) async {
      await open(tester, isOn: false);
      server.pages['org_fire'] = [
        syncPage('one', changes: [subject('a')]),
      ];
      await sync.workOnce();
      internet = InternetAccess.none;
      await storage.say();
      await (await phone.keeper()).signOut();
      sync
        ..turn(isOn: true)
        ..accountChanged();
      await settle(tester);

      expect(await storage.subjects(), isEmpty);
      expect((sync.isMember, sync.nextWorkAt), (false, null));
      expect(
        await storage.stock.waiting(SyncStockOnPhone.accountId),
        hasLength(1),
      );
    });

    testWidgets('in the middle of a round', (tester) async {
      await open(tester, isOn: false);
      server
        ..pages['org_fire'] = [
          syncPage('one', changes: [subject('a')], hasMore: true),
        ]
        ..answering = Completer();
      sync.turn(isOn: true);
      await settle(tester);
      await (await phone.keeper()).signOut();
      server.answering!.complete();
      server.answering = null;
      await settle(tester);

      expect(server.pulls, hasLength(1));
      expect(await storage.subjects(), isEmpty);
      expect((sync.isMember, sync.problem), (false, null));
    });
  });

  testWidgets('a blocked phone keeps nothing', (tester) async {
    await open(tester, isOn: false);
    await sync.workOnce();
    await storage.say();
    server.problems.add(const AccountException(AccountProblem.deviceRevoked));
    await sync.workOnce();

    expect(await storage.stock.told(SyncStockOnPhone.accountId), isEmpty);
    expect((sync.isMember, sync.problem), (false, null));
    expect(await (await phone.keeper()).wasBlocked(), isTrue);
  });

  testWidgets('waits for the password when the server wants it', (
    tester,
  ) async {
    await open(tester, isOn: false);
    final id = await storage.say();
    server.problems.add(const AccountException(AccountProblem.signInNeeded));
    sync.turn(isOn: true);
    await settle(tester);
    expect((sync.failures, sync.nextTryAt), (0, null));
    await settle(tester, const Duration(hours: 2));
    expect(server.pushes, hasLength(1));
    expect((sync.problem, sync.nextTryAt), (SyncProblem.signInNeeded, null));
    // Android need not start the app for it.
    expect((sync.isMember, sync.nextWorkAt), (true, null));

    await phone.signIn();
    sync.accountChanged();
    await settle(tester);
    expect(await stateOf(id), CommandState.received);
    expect(sync.problem, isNull);
  });

  testWidgets('a guest asks the server nothing', (tester) async {
    await open(tester, isSignedIn: false);
    await settle(tester, const Duration(hours: 1));
    expect([...server.pushes, ...server.pulls], isEmpty);
    expect(phone.server.calls, isEmpty);
    expect(sync.isMember, isFalse);
  });

  testWidgets('a broken storage does not use up the battery', (tester) async {
    await open(tester, isOn: false);
    await storage.database.customStatement('DROP TABLE sync_commands');
    sync.turn(isOn: true);
    await settle(tester);
    expect((sync.problem, sync.failures), (SyncProblem.storage, 1));
    expect([...server.pushes, ...server.pulls], isEmpty);
  });

  testWidgets('goes on with the pauses of the last time', (tester) async {
    await open(tester, isOn: false);
    await storage.say();
    server.problems.add(silent);
    final later = OrganisationSync(
      openStock: () async => storage.stock,
      server: server,
      account: await phone.keeper(),
      readDevice: () async =>
          const DeviceReading(internet: InternetAccess.working),
      usesLittleData: () => false,
      onChange: () {},
      clock: tester.binding.clock.now,
      random: NoChance(),
      failures: 3,
    );
    await later.workOnce();
    expect(later.failures, 4);
    expect(
      later.nextWorkAt,
      tester.binding.clock.now().add(const Duration(minutes: 2)),
    );
    later.dispose();
  });
}

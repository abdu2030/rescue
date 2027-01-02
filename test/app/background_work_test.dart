import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/app_services.dart';
import 'package:rescue/app/app_settings.dart';
import 'package:rescue/app/background_work.dart';
import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/app/server_work.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/features/public_records/public_records.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/rescue_device.dart';

import '../support/account_page.dart';
import '../support/fake_records.dart';
import '../support/fake_rescue_device.dart';
import '../support/fake_sync.dart';
import '../support/fake_upload.dart';
import '../support/guest_app.dart';
import '../support/guest_walk.dart';
import '../support/ticking_clock.dart';

/// What the phone does with its servers, and when Android has to start it.
void main() {
  const critical = MessagePriority.critical;
  const hour = Duration(hours: 1);
  late FakeUploadStock reports;
  late FakeCoordinationServer centre;
  late FakeRescueDevice device;
  late AccountOnPhone phone;
  late SyncStockOnPhone commands;
  late FakeSyncServer organisations;
  late RecordsOnPhone records;
  late FakeRecordServer everybody;
  late int closed;
  late DateTime Function() clock;

  Future<AppServices> services() async => guestServices(
    hasSos: false,
    upload: (server: centre, openStock: () async => reports),
    records: (server: everybody, openStock: () async => records.stock),
    sync: (server: organisations, openStock: () async => commands.stock),
    account: (keeper: await phone.keeper(), lock: phone.lock),
    device: device,
    closeStorage: () async => closed++,
  );

  setUp(() async {
    reports = FakeUploadStock();
    centre = FakeCoordinationServer();
    device = FakeRescueDevice();
    clock = DateTime.now;
    phone = AccountOnPhone(clock: () => clock());
    commands = SyncStockOnPhone(() => clock(), identities: phone.identities);
    organisations = FakeSyncServer();
    records = await RecordsOnPhone.open(() => clock());
    everybody = FakeRecordServer();
    closed = 0;
  });
  tearDown(() async {
    await commands.database.close();
    await records.database.close();
  });

  group('without a screen', () {
    setUp(() => clock = tickingClock());

    Future<PlannedWork?> start({int failures = 0}) async {
      await takeWork(await services(), clock: clock);
      expect(device.hasScreen, isFalse);
      return device.work(failures);
    }

    test('sends everything, and closes the storage', () async {
      await phone.signIn();
      reports.add('SOS', priority: critical);
      final id = await commands.say();

      final plan = await start();

      expect(centre.asked, [
        ['SOS'],
      ]);
      expect(organisations.received, [id]);
      expect(plan, (after: hour, isUrgent: false, failures: 0));
      expect(closed, 1);
      expect((centre.isClosed, organisations.closed), (true, 1));
      expect((everybody.asked.length, everybody.closed), (1, 1));
    });

    test('asks for alerts also when a report cannot leave', () async {
      reports.add('SOS', priority: critical);
      centre.problem = const ServerException(ServerProblem.noAnswer);
      expect((await start())!.isUrgent, isTrue);
      expect(everybody.asked, hasLength(1));
    });

    test('no alert is a reason to start the app again', () async {
      reports.add('first');
      everybody.problems.add(const NotFetchedException());
      expect(await start(), isNull);
      expect(everybody.asked, hasLength(1));
    });

    test('a guest needs no next time when nothing waits', () async {
      reports.add('first');
      expect(await start(), isNull);
    });

    test('tries again after a problem, for longer each time', () async {
      reports.add('SOS', priority: critical);
      centre.problem = const ServerException(ServerProblem.noAnswer);
      final first = (await start())!;
      expect((first.isUrgent, first.failures), (true, 1));
      expect(first.after, const Duration(minutes: 1));

      // The app is another one each time. The number comes back from Android.
      final later = (await start(failures: 5))!;
      expect(later.failures, 6);
      expect(later.after, greaterThan(const Duration(minutes: 6)));
      expect(closed, 2);

      // After it worked, the next pause is a short one again.
      centre.problem = null;
      await phone.signIn();
      expect((await start(failures: 6))!.failures, 0);
    });

    test('ends soon when somebody opens the app', () async {
      await phone.signIn();
      await commands.say();
      organisations.answering = Completer();
      await takeWork(await services(), clock: clock);
      final work = device.work(0);
      await pumpEventQueue();
      expect(organisations.pushes, hasLength(1));
      device.stopWork();
      await work;
      expect(closed, 1);
      // Nobody knows whether it arrived, so it goes out again.
      expect(await commands.stock.waiting('acc_abeba'), hasLength(1));
      expect(organisations.pulls, isEmpty);
    });

    test('does not begin when it was stopped before', () async {
      reports.add('first');
      await takeWork(await services());
      final work = device.work(0);
      device.stopWork();
      await work;
      expect((centre.batches.length, closed), (0, 1));
    });
  });

  group('the next time', () {
    late AppSettings settings;
    late ServerWork work;

    Future<void> open() async {
      final current = await services();
      settings = AppSettings(current.settingsStore);
      work = ServerWork(
        current,
        settings: settings,
        onUploaded: () {},
        onSynchronised: () {},
        onMaps: () {},
        onRecords: () {},
      );
      addTearDown(work.dispose);
      await work.workOnce();
    }

    test('of a member is in an hour, or later with little data', () async {
      await phone.signIn();
      await open();
      expect(work.nextWork(isClosing: true)!.after, hour);
      await settings.useLittleData(isOn: true);
      expect(work.nextWork(isClosing: true)!.after, hour * 12);
    });

    test('with an organisation is as the server wants it', () async {
      await phone.signIn();
      everybody.pages.add(
        recordsPage(
          'one',
          changes: [
            await published('settings', PayloadType.serviceSettings, {
              'changesEveryMinutes': 30,
            }),
          ],
        ),
      );
      await open();
      expect(work.sync!.fetchesEvery, const Duration(minutes: 30));
    });

    test('is now when something waits and the app closes', () async {
      device.reading = const DeviceReading(internet: InternetAccess.none);
      reports.add('first');
      await open();
      expect(work.nextWork(isClosing: true), (
        after: Duration.zero,
        isUrgent: false,
        failures: 0,
      ));
      expect(
        work.nextWork(isClosing: false)!.after,
        const Duration(minutes: 1),
      );
    });

    test('is when the first of all may leave', () async {
      await phone.signIn();
      await commands.stock.putOff(await commands.say());
      await open();
      expect(
        work.nextWork(isClosing: true)!.after,
        greaterThan(const Duration(hours: 23)),
      );
      reports.add(
        'later',
        leavesAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      await work.workOnce();
      expect(
        work.nextWork(isClosing: true)!.after,
        lessThan(const Duration(minutes: 6)),
      );
    });
  });

  group('the app', () {
    setUpGuest();

    Future<void> open(WidgetTester tester) async {
      usePhone(tester);
      await tester.pumpWidget(
        RescueMeshApp(
          key: UniqueKey(),
          config: AppEnvironmentConfig(
            environment: AppEnvironment.exercise,
            apiBaseUri: Uri.parse('https://example.invalid'),
          ),
          services: await services(),
        ),
      );
      await tester.pumpAndSettle();
      expect(device.hasScreen, isTrue);
    }

    Future<void> hide(WidgetTester tester) async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
    }

    tearDown(
      () => TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    testWidgets('leaves nothing to Android when nothing waits', (tester) async {
      await open(tester);
      await hide(tester);
      expect(device.plans.last, isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('plans for what waits, also in case the phone goes off', (
      tester,
    ) async {
      device.reading = const DeviceReading(internet: InternetAccess.none);
      await open(tester);
      final before = device.plans.length;
      reports.add('SOS', priority: critical);
      await tester.pumpAndSettle();
      expect(device.plans, hasLength(before + 1));
      expect(device.plans.last!.isUrgent, isTrue);
      await tester.pump(const Duration(minutes: 5));
      expect(device.plans, hasLength(before + 1));

      await hide(tester);
      expect(device.plans.last, (
        after: Duration.zero,
        isUrgent: true,
        failures: 0,
      ));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('works when Android asks for it, and says what is next', (
      tester,
    ) async {
      await open(tester);
      await hide(tester);
      // Another phone came near.
      reports.add('first');
      await tester.pump();
      expect(centre.batches, isEmpty);
      expect(device.plans.last?.after, Duration.zero);
      expect(await device.work(0), isNull);
      expect(centre.asked, [
        ['first'],
      ]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('goes on as soon as there is internet', (tester) async {
      device.reading = const DeviceReading(internet: InternetAccess.none);
      await phone.signIn();
      final id = await commands.say();
      reports.add('first');
      await open(tester);
      expect(centre.batches, isEmpty);
      device.changeInternet(InternetAccess.working);
      await tester.pump();
      await tester.pump();
      expect(centre.batches, hasLength(1));
      expect(organisations.received, [id]);
      await tester.pumpWidget(const SizedBox());
    });
  });
}

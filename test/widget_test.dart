import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/app.dart';
import 'package:rescue/app/app_services.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/design_system/components/info_band.dart';
import 'package:rescue/design_system/components/sos_band.dart';
import 'package:rescue/design_system/components/sos_key.dart';
import 'package:rescue/design_system/components/touch_pause.dart';
import 'package:rescue/design_system/tokens/rescue_colors.dart';
import 'package:rescue/design_system/tokens/rescue_tone.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/emergency_home/emergency_home.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/incident_reporting.dart';
import 'package:rescue_device/device_reading.dart';

import 'support/evidence_fakes.dart';
import 'support/fake_known_phones.dart';
import 'support/fake_message_stock.dart';
import 'support/fake_phone_diagnostics.dart';
import 'support/memory_device_identities.dart';
import 'support/memory_secure_store.dart';
import 'support/rescue_fonts.dart';
import 'support/sos_presses.dart';
import 'support/tracking_fakes.dart';

void main() {
  late FakeSosOutbox sos;
  late FakePhoneDiagnostics diagnostics;
  late FakeDraftStore drafts;
  late FakeIncidentTracking tracking;
  late MemorySecureStore settings;
  setUpAll(loadRescueFonts);
  setUp(() {
    drafts = FakeDraftStore();
    settings = MemorySecureStore();
    tracking = FakeIncidentTracking([
      trackedSos(updates: [trackedUpdate(savedAt: DateTime.now())]),
    ]);
    sos = FakeSosOutbox();
    diagnostics = FakePhoneDiagnostics();
  });

  // Keeps tests away from the real storage of the computer they run on.
  RescueMeshApp createApp() => RescueMeshApp(
    services: AppServices(
      reportingStorage: IncidentReportingStorage(
        openEncrypted: () async =>
            IncidentReportingServices(drafts: drafts, sos: sos),
      ),
      openTracking: () async => tracking,
      diagnostics: diagnostics,
      settingsStore: settings,
      identities: MemoryDeviceIdentities(),
      openKnownPhones: () async => FakeKnownPhones(),
      openMessageStock: () async => FakeMessageStock(),
    ),
  );

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(createApp());
    await tester.pumpAndSettle();
  }

  /// The number for the fire service has the word "Fire" too, and comes first.
  Future<void> tapSign(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
  }

  testWidgets('shows guest emergency home without protected tabs', (
    tester,
  ) async {
    await openApp(tester);

    expect(find.text('Phone working? Call first.'), findsOneWidget);
    expect(find.text('Press and hold'), findsOneWidget);
    expect(find.text('Report what you see'), findsOneWidget);
    expect(find.text('Internet works.'), findsOneWidget);
    expect(find.text('Help'), findsWidgets);
    expect(find.text('Reports'), findsWidgets);
    expect(find.text('Safety'), findsWidgets);
    // Its public places are for everybody.
    expect(find.text('Map'), findsOneWidget);
    for (final protected in ['Tasks', 'Teams', 'Alerts', 'Network']) {
      expect(find.text(protected), findsNothing);
    }
  });

  testWidgets('measures the phone only while the app is visible', (
    tester,
  ) async {
    await openApp(tester);
    expect(diagnostics.reads, 1);

    diagnostics.status = phoneStatus(
      device: const DeviceReading(internet: InternetAccess.none),
    );
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('No internet.'), findsOneWidget);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    final reads = diagnostics.reads;
    await tester.pump(const Duration(minutes: 5));
    expect(diagnostics.reads, reads);

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(diagnostics.reads, greaterThan(reads));
  });

  testWidgets('the number of waiting reports is never an old one', (
    tester,
  ) async {
    PhoneStatus waiting(int reports) => phoneStatus(
      stored: StoredStatus(
        schemaVersion: emptyStorage.schemaVersion,
        hasReserve: true,
        waitingReports: reports,
        unfinishedDrafts: 0,
        messages: const {},
        refusedReceipts: 0,
        evidenceFiles: 0,
        evidenceBytes: 0,
      ),
    );
    diagnostics.status = waiting(2);
    await openApp(tester);
    expect(find.textContaining('2 reports wait'), findsOneWidget);

    diagnostics.status = waiting(1);
    diagnostics.announce();
    // Without waiting for the next measurement after 15 seconds.
    await tester.pumpAndSettle();
    expect(find.textContaining('1 report waits'), findsOneWidget);
  });

  testWidgets('nobody can take the example for a real alert', (tester) async {
    await openApp(tester);
    final example = tester.widget<InfoBand>(
      find.descendant(
        of: find.byType(EmergencyHomeScreen),
        matching: find.byType(InfoBand),
      ),
    );
    expect(example.title, startsWith('Example'));
    expect(example.body, contains('example'));
    expect(example.tone, RescueTone.exercise);
  });

  testWidgets('a guest can check if the phone is ready', (tester) async {
    await openApp(tester);

    await tester.tap(find.text('Internet works.'));
    await tester.pumpAndSettle();
    expect(find.text('Is this phone ready?'), findsOneWidget);
    expect(find.text('This phone is ready'), findsOneWidget);
  });

  Color? groundOf(WidgetTester tester, Finder parent) => tester
      .widget<Material>(
        find.descendant(of: parent, matching: find.byType(Material)),
      )
      .color;

  Future<void> leaveSos(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('holding the field saves exactly one SOS', (tester) async {
    await openApp(tester);

    await holdSos(
      tester,
      find.byType(SosField),
      time: const Duration(milliseconds: 1400),
    );
    await tester.pumpAndSettle();
    expect(sos.saved, isEmpty, reason: 'too short');
    expect(groundOf(tester, find.byType(SosField)), RescueColors.red);
    // Letting go early is the first tap. It is forgotten after a while.
    await tester.pump(sosSecondTapTime);

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(SosField)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Keep holding to save SOS'), findsOneWidget);
    expect(groundOf(tester, find.byType(SosField)), RescueColors.redHeld);
    // Somebody in panic does not let go at once.
    await tester.pump(const Duration(seconds: 3));
    await finger.up();
    await tester.pumpAndSettle();

    expect(sos.saved, hasLength(1));
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    expect(sos.answers, isEmpty);

    await leaveSos(tester);
    await holdSos(tester, find.byType(SosField));
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(2));
    await leaveSos(tester);
  });

  for (final pause in [0, 50, 200, 1000]) {
    testWidgets('many taps with $pause ms between them save one SOS', (
      tester,
    ) async {
      await openApp(tester);

      final field = tester.getCenter(find.byType(SosField));
      await tester.tapAt(field);
      await tester.pump();
      expect(sos.saved, isEmpty);
      expect(find.text('Tap again to save SOS'), findsOneWidget);
      // The third and fourth tap must not answer the first question.
      for (var i = 0; i < 3; i++) {
        await tester.pump(Duration(milliseconds: pause));
        await tester.tapAt(field);
        if (i == 0 && pause == 1000) break;
      }
      await tester.pumpAndSettle();

      expect(sos.saved, hasLength(1));
      expect(sos.answers, isEmpty);
      expect(find.text('What happened?'), findsOneWidget);
      await leaveSos(tester);
    });
  }

  testWidgets('holding the key saves without another question', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Safety'));
    await tester.pumpAndSettle();

    final key = tester.getRect(find.byType(SosKey));
    final finger = await tester.startGesture(key.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    // The thumb covers the key, so the words are above it.
    final words = tester.getRect(find.text('Keep holding to save SOS'));
    expect(words.bottom, lessThanOrEqualTo(key.top));
    await finger.moveBy(const Offset(-6, 20));
    await tester.pump(const Duration(milliseconds: 816));
    await finger.up();
    await tester.pumpAndSettle();

    expect(sos.saved, hasLength(1));
    expect(find.byType(SosField), findsNothing);
    expect(find.text('SOS saved on this phone'), findsOneWidget);
    await leaveSos(tester);
    expect(find.text('Keep holding to save SOS'), findsNothing);
  });

  testWidgets('an SOS that goes on is shown until it ends', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('SOS is active'));
    await tester.pumpAndSettle();
    final safe = find.text('I am safe now');
    await tester.ensureVisible(safe);
    await tester.pumpAndSettle();

    await tester.tap(safe);
    await tester.pumpAndSettle();
    await tester.tap(find.text('No, keep my SOS'));
    await tester.pumpAndSettle();
    expect(tracking.cancelled, isEmpty);

    await tester.tap(safe);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, I am safe'));
    await tester.pumpAndSettle();
    expect(tracking.cancelled, [
      ('inc_sos', CancellationReason.noLongerNeeded),
    ]);

    tracking
      ..incidents = []
      ..announce();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('SOS is active'), findsNothing);
  });

  testWidgets('a number opens the dialler and never calls', (tester) async {
    var canDial = true;
    final calls = recordDeviceCalls(tester, answer: () => canDial);
    await openApp(tester);
    // At its start the app offers to work when Android asks for it.
    calls.clear();

    await tester.tap(find.text('907'));
    await tester.pumpAndSettle();
    expect(calls.map((call) => (call.method, call.arguments)), [
      ('openDialer', '907'),
    ]);
    expect(find.byType(SnackBar), findsNothing);

    canDial = false;
    await tester.tap(find.text('939'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This phone cannot open the dialler. Call 939 from another phone.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('silent mode stays on until somebody turns it off', (
    tester,
  ) async {
    final calls = recordDeviceCalls(tester);
    List<Object?> silent() => [
      for (final call in calls)
        if (call.method == 'setSilent') call.arguments,
    ];
    Brightness brightness() =>
        Theme.of(tester.element(find.text('Silent mode'))).brightness;
    await openApp(tester);
    expect(find.byType(Switch), findsNothing);

    await holdSos(tester, find.byType(SosField));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.light);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(silent(), [true]);
    expect(brightness(), Brightness.dark);
    expect(tester.widget<SosBand>(find.byType(SosBand)).isActive, isFalse);

    await leaveSos(tester);
    expect(brightness(), Brightness.dark);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(silent(), [true, false]);
    expect(find.text('Silent mode'), findsNothing);
  });

  testWidgets('a sign begins a report of its kind', (tester) async {
    await openApp(tester);
    await tapSign(tester, 'Injury');
    await tester.pumpAndSettle();
    expect(find.text('Where is it?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'At the bus stop');
    await tester.tap(find.text('Finish later'));
    await tester.pumpAndSettle();

    // Another emergency gets its own report, and the first one stays.
    await tapSign(tester, 'Fire');
    await tester.pumpAndSettle();
    expect(find.text('Where is it?'), findsOneWidget);
    expect(find.text('At the bus stop'), findsNothing);
    await tester.tap(find.text('Finish later'));
    await tester.pumpAndSettle();
    expect(
      [
        for (final draft in drafts.unfinished)
          (draft.type, draft.placeDescription),
      ],
      [(IncidentType.medical, 'At the bus stop'), (IncidentType.fire, '')],
    );
  });

  testWidgets('the red field promises nothing the phone cannot do', (
    tester,
  ) async {
    const promise = 'It is saved on this phone first.';
    diagnostics.status = phoneStatus(stored: null);
    await openApp(tester);
    expect(
      find.text('This phone cannot save an SOS right now. Internet works.'),
      findsOneWidget,
    );
    expect(find.text(promise), findsNothing);
    expect(find.textContaining('Saving may fail.'), findsOneWidget);

    await tester.tap(find.text('Safety'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SosKey));
    await tester.pumpAndSettle();
    expect(find.text(promise), findsNothing);

    // It changes while the question is open.
    diagnostics.status = phoneStatus();
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text(promise), findsOneWidget);
  });

  testWidgets('the SOS key asks before it saves', (tester) async {
    await openApp(tester);
    expect(find.byType(SosKey), findsNothing, reason: 'the field is enough');
    await tester.tap(find.text('Safety'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(SosKey));
    await tester.pumpAndSettle();
    expect(sos.saved, isEmpty);
    await tester.pump(TouchPause.time);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.byType(SosField), findsNothing);
    expect(sos.saved, isEmpty);

    await tester.tap(find.byType(SosKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SosField));
    await tester.tap(find.byType(SosField), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byType(SosField), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(1));
    expect(find.text('SOS saved on this phone'), findsOneWidget);

    await leaveSos(tester);
    expect(find.text('Flood water'), findsOneWidget);
  });

  for (final pause in [0, 20, 80, 150, 300]) {
    testWidgets('a second tap on the key after $pause ms never closes the '
        'field', (tester) async {
      await openApp(tester);
      await tester.tap(find.text('Safety'));
      await tester.pumpAndSettle();

      final key = tester.getCenter(find.byType(SosKey));
      await tester.tapAt(key);
      if (pause > 0) await tester.pump();
      await tester.pump(Duration(milliseconds: pause));
      await tester.tapAt(key);
      await tester.pumpAndSettle();

      // The second tap is either too early, or it is the wanted one.
      final isAsking = find.byType(SosField).evaluate().length;
      expect(isAsking + sos.saved.length, 1);
      await tester.pump(const Duration(seconds: 11));
    });
  }

  testWidgets('an SOS in the middle of a report keeps the report', (
    tester,
  ) async {
    await openApp(tester);
    await tapSign(tester, 'Flood');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Behind the school');

    await tester.tap(find.byType(SosKey));
    await tester.pumpAndSettle();
    await tester.pump(TouchPause.time);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Behind the school'), findsOneWidget);

    await tester.tap(find.byType(SosKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SosField));
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(1));
    await leaveSos(tester);
    expect(find.text('Where is it?'), findsOneWidget);
    expect(find.text('Behind the school'), findsOneWidget);

    await holdSos(tester, find.byType(SosKey));
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(2));
    await leaveSos(tester);
    expect(find.text('Behind the school'), findsOneWidget);
  });

  testWidgets('a guest can follow the reports of this phone', (tester) async {
    await openApp(tester);

    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();

    expect(find.text('1 report is only on this phone'), findsOneWidget);
    expect(find.textContaining(trackedSos().shortCode), findsOneWidget);
  });

  testWidgets('the menu changes the display and the side of the SOS key', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    Future<void> choose(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final phone = tester.view.physicalSize;
    expect(tester.getBottomRight(find.byType(SosKey)).dx, phone.width);
    await choose('Left');
    expect(tester.getBottomLeft(find.byType(SosKey)).dx, 0);
    await holdSos(tester, find.byType(SosKey));
    await tester.pumpAndSettle();
    expect(sos.saved, hasLength(1));
    await leaveSos(tester);

    await choose('Dark');
    final menu = tester.element(find.text('Dark'));
    expect(Theme.of(menu).brightness, Brightness.dark);
    expect(settings.values.values, unorderedEquals(['left', 'dark']));

    // The next start of the app knows both.
    await tester.pumpWidget(const SizedBox());
    await openApp(tester);
    await tester.tap(find.text('Safety'));
    await tester.pumpAndSettle();
    final key = tester.element(find.byType(SosKey));
    expect(Theme.of(key).brightness, Brightness.dark);
    expect(tester.getBottomLeft(find.byType(SosKey)).dx, 0);
  });
}

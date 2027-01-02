import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/position/position.dart';
import 'package:rescue/design_system/components/sign_row.dart';
import 'package:rescue/design_system/components/tone_sign.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';
import 'package:rescue/design_system/tokens/rescue_tone.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_map/map_look.dart';

import '../../support/drawn_map.dart';
import '../../support/fake_positions.dart';
import '../../support/map_on_screen.dart';
import '../../support/moving_ink.dart';
import '../../support/page_in_app.dart';

void main() {
  final noon = MapOnScreen.noon;
  final middle = addisMiddle;

  MapPlace shelter({
    double away = 300,
    ShelterState state = ShelterState.open,
    int? freePlaces,
    Duration age = const Duration(minutes: 40),
  }) => testPlace(
    point: middle.moved(away, 90),
    confirmedAt: noon.subtract(age),
    shelter: state,
    freePlaces: freePlaces,
    note: 'Enter from the stadium side.',
  );
  MapPlace flood({double away = 5000}) => testPlace(
    id: 'place_flood',
    kind: PlaceKind.hazard,
    name: 'Flood water',
    point: middle.moved(away, 180),
    confirmedAt: noon.subtract(const Duration(hours: 8)),
    radiusMeters: 400,
    endsAt: noon.add(const Duration(hours: 3)),
  );
  final emergency = MapPlace(
    id: 'emergency/msg_1',
    kind: PlaceKind.emergency,
    name: 'K7M-4QX',
    point: middle.moved(800, 0),
    source: 'Fire brigade',
    confirmedAt: noon.subtract(const Duration(minutes: 5)),
    emergency: (organisationId: 'org_fire', incidentId: 'inc_1'),
    incidentType: 'flood',
    sentPeople: 2,
    isDisputed: true,
  );

  Future<void> show(
    WidgetTester tester,
    MapOnScreen app, [
    Widget Function(MapTools tools)? page,
  ]) => showPage(tester, app.screen(page));

  Future<void> tap(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  /// The person is in the middle of the map, which the cross shows first.
  Future<void> markMiddle(WidgetTester tester, {double zoom = 17}) async {
    await tap(tester, 'Mark where I am');
    await tester
        .state<DrawnMapState>(find.byType(DrawnMap).last)
        .moveTo(
          MapCamera(
            latitude: middle.latitude,
            longitude: middle.longitude,
            zoom: zoom,
          ),
        );
    await tester.pumpAndSettle();
    await tap(tester, 'Use this point');
  }

  group('above the map stands how old it is', () {
    for (final (name, map, now, text, isProblem) in [
      (
        'a new one',
        MapOnScreen.shownMap(),
        noon,
        'Map of Addis Ababa, 3 days old',
        false,
      ),
      (
        'after 30 days',
        MapOnScreen.shownMap(madeOn: DateTime.utc(2026, 7, 5)),
        noon,
        'Map of Addis Ababa, 31 days old. Update it when you have internet.',
        true,
      ),
      (
        'after its end',
        MapOnScreen.shownMap(
          madeOn: DateTime.utc(2026, 2, 5),
          endsOn: DateTime.utc(2026, 8, 4),
        ),
        noon,
        'Map of Addis Ababa, 181 days old. Roads may have changed.',
        true,
      ),
      (
        'one that the server took back',
        MapOnScreen.shownMap(isWithdrawn: true),
        noon,
        'The server took the map of Addis Ababa back. It may be wrong.',
        true,
      ),
      (
        'on a phone without the time',
        MapOnScreen.shownMap(),
        DateTime(1970, 1, 2),
        'Map of Addis Ababa, made on Aug 2, 2026',
        false,
      ),
    ]) {
      testWidgets(name, (tester) async {
        final app = MapOnScreen(maps: [map])..now = now;
        await show(tester, app);
        expect(find.byType(DrawnMap), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (it) => it is ToneSign && it.icon == RescueIcons.warning,
          ),
          isProblem ? findsOneWidget : findsNothing,
        );
        await tap(tester, text);
        expect(app.asked, ['saved maps']);
      });
    }
  });

  testWidgets('the name of who made the map is always visible', (tester) async {
    await show(tester, MapOnScreen());
    expect(find.text('© OpenStreetMap').hitTestable(), findsOneWidget);
  });

  testWidgets('a person marks where they are and sees the nearest safe place', (
    tester,
  ) async {
    final app = MapOnScreen(
      places: [
        shelter(away: 1240, freePlaces: 60),
        testPlace(
          id: 'place_full',
          name: 'Full school',
          point: middle.moved(200, 0),
          confirmedAt: noon,
          shelter: ShelterState.full,
        ),
      ],
    );
    await show(tester, app);
    expect(
      find.text('Mark where you are. Then you see the nearest safe place.'),
      findsOneWidget,
    );
    expect(find.text('Nearest safe place'), findsNothing);

    await markMiddle(tester);
    expect(find.text('Nearest safe place'), findsOneWidget);
    expect(find.text('Meskel Square shelter'), findsOneWidget);
    expect(find.text('1.2 km to the east'), findsOneWidget);
    expect(find.text('Open, 60 free places'), findsOneWidget);
    expect(find.text('Confirmed 40 min ago (11:20\u00a0AM)'), findsOneWidget);
    expect(drawnMap(tester).featuresOf('here'), hasLength(1));
    // It went nowhere, and nobody asked another app.
    expect([...app.asked, ...app.shared], isEmpty);
  });

  testWidgets('a person can share where they are, as exactly as they know it', (
    tester,
  ) async {
    final app = MapOnScreen(places: [shelter()]);
    await show(tester, app);
    // Nobody sends the middle of the map by mistake.
    expect(find.text('Share where I am'), findsNothing);
    await markMiddle(tester);
    final here = app.controller.here!.point;
    await tap(tester, 'Share where I am');
    expect(
      app.shared.single,
      pointText(here, name: 'I was here at 12:00\u00a0PM'),
    );
    expect(pointIn(app.shared.single)!.distanceTo(here), lessThan(2));

    app.controller.mark(pinAt(here, accuracyMeters: 831));
    await tester.pumpAndSettle();
    await tap(tester, 'All places');
    await tap(tester, 'Share where I am');
    expect(
      app.shared.last,
      pointText(here, name: 'I was here at 12:00\u00a0PM, within about 840 m'),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Somebody who chose a place wants to share that one.
    app.controller.choose(app.controller.places.single);
    await tester.pumpAndSettle();
    expect(find.text('Share where I am'), findsNothing);
  });

  group('the phone finds its position', () {
    late MapOnScreen app;
    Position? chosen;

    /// The page on which somebody chooses a point.
    Future<void> openPin(WidgetTester tester, {bool hasMap = true}) async {
      chosen = null;
      app = MapOnScreen(maps: hasMap ? null : []);
      await show(
        tester,
        app,
        (tools) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                chosen = await tools.open<Position>(PinPage(tools: tools)),
            child: const Text('Open'),
          ),
        ),
      );
      await tap(tester, 'Open');
    }

    Future<void> find200mAway(WidgetTester tester) async {
      await tester.tap(find.text('Find my position'));
      await tester.pump();
      await tester.pump();
      final at = middle.moved(200, 90);
      app.reader.find(measured(latitude: at.latitude, longitude: at.longitude));
      await tester.pumpAndSettle();
    }

    testWidgets('only after somebody asked for it', (tester) async {
      await openPin(tester);
      await tester.pump(const Duration(minutes: 2));
      expect((app.reader.listeners, app.reader.questions), (0, 0));
    });

    testWidgets('and the map goes there', (tester) async {
      await openPin(tester);
      await find200mAway(tester);
      expect(inkLeftBehind(), isEmpty);
      final map = tester.state<DrawnMapState>(find.byType(DrawnMap).last);
      expect(
        MapPoint(
          map.camera.latitude,
          map.camera.longitude,
        ).distanceTo(middle.moved(200, 90)),
        lessThan(1),
      );
      expect(
        find.text('Within about 18 m. Just now (12:00\u00a0PM)'),
        findsOneWidget,
      );
      await tap(tester, 'Use this point');
      expect(chosen!.source, PositionSource.gps);
      expect(chosen!.accuracyMeters, 18);
      expect(chosen!.capturedAt, noon);
      expect(app.reader.listeners, 0);
    });

    testWidgets('and a better point of the person is a pin', (tester) async {
      await openPin(tester);
      await find200mAway(tester);
      final to = middle.moved(260, 90);
      await tester
          .state<DrawnMapState>(find.byType(DrawnMap).last)
          .moveTo(
            MapCamera(latitude: to.latitude, longitude: to.longitude, zoom: 17),
          );
      await tester.pumpAndSettle();
      expect(find.textContaining('Within about'), findsNothing);
      await tap(tester, 'Use this point');
      expect(chosen!.source, PositionSource.pin);
      expect(chosen!.point.distanceTo(to), lessThan(1));
    });

    testWidgets('and somebody can stop the map on its way', (tester) async {
      await openPin(tester);
      final map = tester.state<DrawnMapState>(find.byType(DrawnMap).last)
        ..isSlow = true;
      await find200mAway(tester);
      final before = map.camera;
      // A finger holds the map. It stands still, but not where it should.
      map.widget.follower.onMoved(before);
      await tester.pumpAndSettle();
      await tap(tester, 'Use this point');
      expect(chosen!.source, PositionSource.pin);
      expect(
        chosen!.point.distanceTo(MapPoint(before.latitude, before.longitude)),
        lessThan(1),
      );
    });

    testWidgets('and counts before the map is there', (tester) async {
      await openPin(tester);
      tester.state<DrawnMapState>(find.byType(DrawnMap).last).isSlow = true;
      await find200mAway(tester);
      await tap(tester, 'Use this point');
      expect(chosen!.source, PositionSource.gps);
    });

    testWidgets('also without a map', (tester) async {
      await openPin(tester, hasMap: false);
      expect(find.text('Use this point'), findsNothing);
      await find200mAway(tester);
      await tap(tester, 'Use this point');
      expect(chosen!.point.distanceTo(middle.moved(200, 90)), lessThan(1));
    });

    testWidgets('or says why not', (tester) async {
      await openPin(tester);
      app.reader.access = PositionAccess.off;
      await tap(tester, 'Find my position');
      expect(find.text('Location is off on this phone'), findsOneWidget);
      await tap(tester, 'Open location settings');
      expect(app.opened, [SettingsPage.position]);
    });
  });

  testWidgets('a mark can be taken away again', (tester) async {
    final app = MapOnScreen(places: [shelter()]);
    await show(tester, app);
    await markMiddle(tester);
    await tap(tester, 'Change where I am');
    await tap(tester, 'Remove my mark');
    expect(app.controller.here, isNull);
    expect(drawnMap(tester).featuresOf('here'), isEmpty);
  });

  testWidgets('without an open place, the page says so', (tester) async {
    await show(
      tester,
      MapOnScreen(
        places: [
          shelter(state: ShelterState.closed),
          flood(),
        ],
      ),
    );
    await markMiddle(tester);
    expect(find.text('This phone knows no open safe place'), findsOneWidget);
  });

  testWidgets('whoever is in a danger area reads that first', (tester) async {
    await show(tester, MapOnScreen(places: [shelter(), flood(away: 100)]));
    await markMiddle(tester);
    final warning = find.text('You marked a point in a danger area');
    expect(warning, findsOneWidget);
    expect(find.text('Flood water'), findsOneWidget);
    expect(
      find.text(
        'Keep out of the striped area. The way there may have changed.',
      ),
      findsOneWidget,
    );
    // The shelter next to it is in the water too.
    expect(find.text('This phone knows no open safe place'), findsOneWidget);
  });

  testWidgets('a rough mark gives no direction, and no false safety', (
    tester,
  ) async {
    final app = MapOnScreen(places: [shelter(away: 1240), flood(away: 1000)]);
    await show(tester, app);
    // A finger covers 837 m on this map.
    await markMiddle(tester, zoom: 11);
    expect(app.controller.here!.accuracyMeters, 831);
    expect(find.text('You may be in a danger area'), findsOneWidget);
    expect(find.text('Less than 2.1 km away'), findsOneWidget);
    await tap(tester, 'Meskel Square shelter');
    expect(
      find.text('Mark more exactly where you are to see the direction.'),
      findsOneWidget,
    );
    expect(find.byIcon(RescueIcons.arrow), findsNothing);
  });

  testWidgets('a place on the map opens its page', (tester) async {
    final app = MapOnScreen(places: [shelter(freePlaces: 1)]);
    await show(tester, app);
    drawnMap(tester).press('place_shelter');
    await tester.pumpAndSettle();
    expect(drawnMap(tester).featuresOf('chosen'), hasLength(1));
    expect(find.text('Shelter'), findsOneWidget);

    await tap(tester, 'Meskel Square shelter');
    for (final text in [
      'Open, 1 free place',
      'From: Bole sub-city',
      'Enter from the stadium side.',
      'This is a straight line, not a road. Roads may be blocked.',
    ].take(3)) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tap(tester, 'Share this place');
    final point = app.controller.place('place_shelter')!.point;
    expect(app.shared.single, pointText(point, name: 'Meskel Square shelter'));
    await tap(tester, 'Show on the map');
    expect(app.asked, ['map']);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(tester, 'Close');
    expect(drawnMap(tester).featuresOf('chosen'), isEmpty);
  });

  testWidgets('any other point has a distance, and can be shared', (
    tester,
  ) async {
    final app = MapOnScreen(places: [flood(away: 2000)]);
    await show(tester, app);
    await markMiddle(tester);
    final point = middle.moved(2000, 180);
    drawnMap(tester).widget.follower.onPressed(
      MapPress(latitude: point.latitude, longitude: point.longitude),
    );
    await tester.pumpAndSettle();
    expect(find.text('This point is in a danger area'), findsOneWidget);
    expect(find.text('2 km to the south'), findsOneWidget);
    await tap(tester, 'Chosen point');
    await tap(tester, 'Share this place');
    expect(app.shared.single, pointText(point));
  });

  group('a shelter says what is known (MAP-009)', () {
    for (final (name, place, text, tone) in [
      ('open', shelter(), 'Open', RescueTone.safe),
      (
        'without room',
        shelter(freePlaces: 0),
        'Open, no free place',
        RescueTone.safe,
      ),
      ('full', shelter(state: ShelterState.full), 'Full', RescueTone.warning),
      (
        'closed',
        shelter(state: ShelterState.closed),
        'Closed',
        RescueTone.warning,
      ),
      (
        'not confirmed for six hours',
        shelter(freePlaces: 60, age: const Duration(hours: 6)),
        'Open, 60 free places. Not confirmed lately.',
        RescueTone.warning,
      ),
    ]) {
      testWidgets(name, (tester) async {
        final app = MapOnScreen(places: [place]);
        await show(tester, app, (tools) => PlacesPage(tools: tools));
        expect(find.text(text), findsOneWidget);
        final mark = tester
            .widgetList<ToneSign>(
              find.descendant(
                of: find.byType(SignStateLine),
                matching: find.byType(ToneSign),
              ),
            )
            .single;
        expect(mark.tone, tone);
        final sign = tester.widget<SignRow>(
          find.widgetWithText(SignRow, 'Meskel Square shelter'),
        );
        expect(
          sign.tone,
          place.takesPeople ? RescueTone.safe : RescueTone.info,
        );
      });
    }
  });

  testWidgets('a state gets old while the page is open', (tester) async {
    final app = MapOnScreen(
      places: [shelter(age: const Duration(hours: 5, minutes: 59))],
    );
    await show(
      tester,
      app,
      (tools) => PlacePage('place_shelter', tools: tools),
    );
    expect(find.text('Open'), findsOneWidget);
    app.now = noon.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Open. Not confirmed lately.'), findsOneWidget);
  });

  testWidgets('a place that goes away says so on its page', (tester) async {
    final app = MapOnScreen(places: [shelter()]);
    await show(
      tester,
      app,
      (tools) => PlacePage('place_shelter', tools: tools),
    );
    app.show(const []);
    await tester.pumpAndSettle();
    expect(find.text('This is not on the map any more'), findsOneWidget);
    expect(find.text('Share this place'), findsNothing);
  });

  testWidgets('a danger area says how far it reaches and when it ends', (
    tester,
  ) async {
    await show(
      tester,
      MapOnScreen(places: [flood()]),
      (tools) => PlacePage('place_flood', tools: tools),
    );
    expect(find.text('400 m around this point'), findsOneWidget);
    expect(find.text('Until 3:00\u00a0PM'), findsOneWidget);
    // An old warning still counts.
    expect(find.textContaining('Not confirmed lately'), findsNothing);
  });

  group('without a map', () {
    testWidgets('the list has every place, and dangers are first', (
      tester,
    ) async {
      final app = MapOnScreen(maps: const [], places: [shelter(), flood()]);
      await show(tester, app);
      expect(find.byType(DrawnMap), findsNothing);
      expect(find.text('No map is saved'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Flood water')).dy,
        lessThan(tester.getTopLeft(find.text('Meskel Square shelter')).dy),
      );
      await tap(tester, 'Choose a map');
      expect(app.asked, ['saved maps']);
    });

    testWidgets('a person can still type where they are', (tester) async {
      final app = MapOnScreen(maps: const [], places: [shelter(away: 700)]);
      await show(tester, app);
      await tap(tester, 'Mark where I am');
      await tap(tester, 'Type the numbers instead');
      await tester.enterText(find.byType(TextField), numbersOf(middle));
      await tester.pumpAndSettle();
      await tap(tester, 'Find it');
      expect(app.controller.here!.point.distanceTo(middle), lessThan(2));
      expect(find.text('700 m to the east'), findsOneWidget);
    });

    testWidgets('a broken file does not hide the places', (tester) async {
      final app = MapOnScreen(places: [shelter()]);
      await show(tester, app);
      drawnMap(tester).widget.follower.onFailed('no such file');
      await tester.pumpAndSettle();
      expect(find.text('This phone cannot draw the map'), findsOneWidget);
      expect(find.text('Meskel Square shelter'), findsOneWidget);
      expect(find.byType(DrawnMap), findsNothing);
    });

    testWidgets('a version without a server says so', (tester) async {
      await show(
        tester,
        MapOnScreen(maps: const [], canReceive: false, hasSavedMaps: false),
      );
      expect(
        find.text('This version cannot load maps or places.'),
        findsNWidgets(2),
      );
      expect(find.text('Choose a map'), findsNothing);
    });
  });

  group('an emergency', () {
    testWidgets('opens its own page and cannot be shared', (tester) async {
      final app = MapOnScreen(places: [emergency]);
      await show(tester, app);
      drawnMap(tester).press('emergency/msg_1');
      await tester.pumpAndSettle();
      await tap(tester, 'Flood, K7M-4QX');
      expect(find.text('Members put it at different places'), findsOneWidget);
      expect(find.text('2 people were sent here'), findsOneWidget);
      expect(
        find.text('The map never shows where they are now.'),
        findsOneWidget,
      );
      expect(find.text('Share this place'), findsNothing);
      await tap(tester, 'Open this emergency');
      expect(app.asked, ['emergency K7M-4QX']);
    });

    testWidgets('is not in the list while the account is locked', (
      tester,
    ) async {
      final app = MapOnScreen(isLocked: true);
      await show(tester, app, (tools) => PlacesPage(tools: tools));
      await tap(tester, 'Unlock to see emergencies');
      expect(app.asked, ['unlock']);
    });
  });

  group('the arrow', () {
    Future<MapOnScreen> open(
      WidgetTester tester,
      Stream<Heading> headings,
    ) async {
      final app = MapOnScreen(places: [shelter()])..headings = headings;
      app.controller.mark(pinAt(middle, accuracyMeters: 10));
      await show(
        tester,
        app,
        (tools) => PlacePage('place_shelter', tools: tools),
      );
      return app;
    }

    double turnOf(WidgetTester tester) {
      final arrow = find.ancestor(
        of: find.byIcon(RescueIcons.arrow),
        matching: find.byType(Transform),
      );
      final matrix = tester.widget<Transform>(arrow.first).transform;
      return atan2(matrix.entry(1, 0), matrix.entry(0, 0)) * 180 / pi;
    }

    testWidgets('turns with the phone', (tester) async {
      final compass = StreamController<Heading>();
      addTearDown(compass.close);
      await open(tester, compass.stream);
      // The shelter is in the east.
      for (final (heading, turn, words) in [
        (90.0, 0.0, 'Straight ahead'),
        (70.0, 20.0, 'Straight ahead'),
        (0.0, 90.0, 'To your right'),
        (180.0, -90.0, 'To your left'),
        (270.0, 180.0, 'Behind you'),
      ]) {
        compass.add((degrees: heading, isExact: true));
        await tester.pumpAndSettle();
        expect(
          (turnOf(tester) - turn).abs() % 360,
          anyOf(lessThan(1), greaterThan(359)),
          reason: '$heading',
        );
        expect(find.text(words), findsOneWidget, reason: '$heading');
      }
      compass.add((degrees: 0, isExact: false));
      await tester.pumpAndSettle();
      expect(
        find.text('The compass is not exact now. Go away from metal.'),
        findsOneWidget,
      );
    });

    testWidgets('points as on a map when the phone has no compass', (
      tester,
    ) async {
      await open(tester, const Stream.empty());
      expect(turnOf(tester), closeTo(90, 1));
      expect(
        find.text('The arrow is right when the top of the phone points north.'),
        findsOneWidget,
      );
      expect(find.text('300 m to the east'), findsOneWidget);
    });

    testWidgets('asks the compass only while the app is visible', (
      tester,
    ) async {
      var listening = 0;
      await open(
        tester,
        Stream<Heading>.multi((events) {
          listening++;
          events.onCancel = () => listening--;
        }),
      );
      expect(listening, 1);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(listening, 0);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      expect(listening, 1);
      await tester.pumpWidget(const SizedBox());
      expect(listening, 0);
    });
  });

  group('the buttons of the map', () {
    testWidgets('make it larger and smaller, and turn it back', (tester) async {
      await show(tester, MapOnScreen());
      final map = drawnMap(tester);
      final before = map.camera.zoom;
      await tester.tap(find.byTooltip('Closer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Closer'));
      await tester.pumpAndSettle();
      expect(map.camera.zoom, closeTo(before + 2, .001));
      await tester.tap(find.byTooltip('Further away'));
      await tester.pumpAndSettle();
      expect(map.camera.zoom, closeTo(before + 1, .001));

      expect(find.byTooltip('Turn north to the top'), findsNothing);
      await map.moveTo(
        const MapCamera(latitude: 9, longitude: 38.7, zoom: 13, turn: 40),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Turn north to the top'));
      await tester.pumpAndSettle();
      expect((map.camera.turn, map.camera.zoom), (0, 13));
      expect(find.byTooltip('Turn north to the top'), findsNothing);
    });

    testWidgets('a group opens when somebody presses it', (tester) async {
      final app = MapOnScreen(places: [shelter()]);
      await show(tester, app);
      final map = drawnMap(tester);
      final before = map.camera.zoom;
      map.widget.follower.onPressed(
        const MapPress(latitude: 9, longitude: 38.7, isGroup: true),
      );
      await tester.pumpAndSettle();
      expect(map.camera.zoom, closeTo(before + 2, .001));
      expect((map.camera.latitude, map.camera.longitude), (9, 38.7));
      expect(app.controller.chosenPoint, isNull);
    });

    testWidgets('show another saved area', (tester) async {
      final app = MapOnScreen(
        maps: [
          MapOnScreen.shownMap(),
          MapOnScreen.shownMap(areaId: 'adama', name: 'Adama'),
        ],
      );
      await show(tester, app);
      expect(find.text('Map of Adama, 3 days old'), findsOneWidget);
      await tester.tap(find.byTooltip('Show another area'));
      await tester.pumpAndSettle();
      await tap(tester, 'Addis Ababa');
      expect(find.text('Map of Addis Ababa, 3 days old'), findsOneWidget);
      expect(drawnMap(tester).widget.look.style, contains('addis.pmtiles'));
    });
  });

  testWidgets('a pin is as exact as the map is large', (tester) async {
    final app = MapOnScreen();
    await show(tester, app);
    await tap(tester, 'Mark where I am');
    expect(find.textContaining('Go closer to be more exact.'), findsOneWidget);
    await tester
        .state<DrawnMapState>(find.byType(DrawnMap).last)
        .moveTo(
          const MapCamera(latitude: 9.0105, longitude: 38.7613, zoom: 17),
        );
    await tester.pumpAndSettle();
    expect(find.text('Exact to about 13 m'), findsOneWidget);
    await tap(tester, 'Use this point');
    expect(app.controller.here!.point, MapPoint(9.0105, 38.7613));
    expect(app.controller.here!.accuracyMeters, 13);
  });

  testWidgets('a map that nobody sees is not drawn, and begins where it was', (
    tester,
  ) async {
    final app = MapOnScreen(places: [shelter()]);
    Widget page({required int index}) => app.screen(
      (tools) => Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            MapScreen(tools: tools),
            const Text('Another page'),
          ],
        ),
      ),
    );
    await showPage(tester, page(index: 0));
    await drawnMap(
      tester,
    ).moveTo(const MapCamera(latitude: 9, longitude: 38.7, zoom: 14));
    await tester.pumpAndSettle();
    await showPage(tester, page(index: 1));
    expect(find.byType(DrawnMap, skipOffstage: false), findsNothing);
    await showPage(tester, page(index: 0));
    expect(
      (drawnMap(tester).camera.latitude, drawnMap(tester).camera.zoom),
      (9, 14),
    );
  });

  testWidgets('a text without a position has no answer', (tester) async {
    await show(
      tester,
      MapOnScreen(),
      (_) => const FindPage(text: 'geo:0,0?q=A'),
    );
    expect(find.text('This text has no position in it.'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Find it');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Here: 9.01050, 38.76130');
    await tester.pumpAndSettle();
    expect(find.text('This text has no position in it.'), findsNothing);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });
}

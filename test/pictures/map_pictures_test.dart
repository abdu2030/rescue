import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/design_system/tokens/rescue_icons.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_map/map_look.dart';

import '../support/fake_positions.dart';
import '../support/map_on_screen.dart';
import '../support/screen_picture.dart';
import '../support/shown_maps.dart';

/// The pages with the offline maps and the places on them. New pictures:
/// `flutter test test/pictures --update-goldens`.
void main() {
  final addis = shownEdition();
  final older = shownEdition(version: 2, madeOn: DateTime.utc(2026, 6, 20));
  final adama = shownEdition(
    areaId: 'adama',
    name: 'Adama',
    version: 1,
    megabytes: 21,
  );

  void picture(String name, ShownMaps maps) => testWidgets(
    name,
    (tester) => takePictures(tester, 'maps_$name', maps.screen),
  );

  picture('unknown', ShownMaps()..knowsOffers = false);

  picture(
    'none',
    ShownMaps(
      areas: [
        MapArea(id: 'adama', update: adama),
        MapArea(id: 'addis', update: addis),
      ],
    ),
  );

  picture(
    'loading',
    ShownMaps(
      areas: [
        MapArea(
          id: 'adama',
          loading: shownLoading(adama, megabytes: 0),
          hold: MapHold.turn,
        ),
        MapArea(id: 'addis', active: older, loading: shownLoading(addis)),
      ],
    ),
  );

  picture(
    'waiting',
    ShownMaps(
      areas: [
        MapArea(
          id: 'adama',
          loading: shownLoading(adama, megabytes: 4),
          hold: MapHold.paused,
        ),
        MapArea(id: 'addis', loading: shownLoading(addis), hold: MapHold.wifi),
        MapArea(
          id: 'gondar',
          loading: shownLoading(
            shownEdition(areaId: 'gondar', name: 'Gondar', version: 1),
            isRetry: true,
          ),
          hold: MapHold.server,
        ),
      ],
    )..nextTryAt = DateTime(2026, 8, 5, 12, 4),
  );

  picture(
    'saved',
    ShownMaps(
      areas: [
        MapArea(id: 'adama', active: adama),
        MapArea(id: 'addis', active: addis, earlier: older),
      ],
    ),
  );

  picture(
    'warnings',
    ShownMaps(
      areas: [
        MapArea(id: 'addis', active: older, update: addis),
        MapArea(
          id: 'gondar',
          active: shownEdition(
            areaId: 'gondar',
            name: 'Gondar',
            madeOn: DateTime.utc(2026, 1, 4),
            endsOn: DateTime.utc(2026, 7, 31),
          ),
        ),
        MapArea(id: 'adama', active: adama, withdrawnAt: DateTime(2026, 8, 4)),
      ],
    ),
  );

  picture(
    'refused',
    ShownMaps(
      areas: [
        MapArea(
          id: 'addis',
          active: older,
          update: addis,
          refused: shownRefusal(addis, MapState.returned),
        ),
        MapArea(
          id: 'adama',
          update: adama,
          refused: shownRefusal(adama, MapState.damaged),
        ),
      ],
    )..hasFailed = true,
  );

  group('the map', _mapPictures);
}

void _mapPictures() {
  final noon = MapOnScreen.noon;
  DateTime ago(Duration age) => noon.subtract(age);
  final middle = addisMiddle;

  final shelter = testPlace(
    point: middle.moved(1240, 60),
    confirmedAt: ago(const Duration(minutes: 40)),
    freePlaces: 60,
    note: 'Enter from the stadium side.',
  );
  final full = testPlace(
    id: 'place_hall',
    name: 'Sports hall at the ring road',
    point: middle.moved(1700, 200),
    confirmedAt: ago(const Duration(hours: 9)),
    shelter: ShelterState.full,
  );
  final hospital = testPlace(
    id: 'place_hospital',
    kind: PlaceKind.hospital,
    name: 'Black Lion Hospital',
    point: middle.moved(1800, 330),
    confirmedAt: ago(const Duration(hours: 2)),
    source: 'Ministry of Health',
  );
  final flood = testPlace(
    id: 'place_flood',
    kind: PlaceKind.hazard,
    name: 'Flood water',
    point: middle.moved(1500, 120),
    confirmedAt: ago(const Duration(minutes: 15)),
    radiusMeters: 500,
    endsAt: noon.add(const Duration(hours: 4)),
  );
  final road = testPlace(
    id: 'place_road',
    kind: PlaceKind.blockedRoad,
    name: 'Bridge at the river',
    point: middle.moved(1300, 270),
    confirmedAt: ago(const Duration(hours: 1)),
    endsAt: noon.add(const Duration(hours: 2)),
  );
  final emergency = MapPlace(
    id: 'emergency/msg_1',
    kind: PlaceKind.emergency,
    name: 'K7M-4QX',
    point: middle.moved(900, 10),
    source: 'Fire brigade',
    confirmedAt: ago(const Duration(minutes: 5)),
    accuracyMeters: 60,
    emergency: (organisationId: 'org_fire', incidentId: 'inc_1'),
    incidentType: 'fire',
    sentPeople: 2,
    isDisputed: true,
    isPractice: true,
  );
  final all = [shelter, full, hospital, flood, road];

  void picture(
    String name,
    MapOnScreen app, [
    Widget Function(MapTools tools)? page,
  ]) => testWidgets(
    name,
    (tester) => takePictures(tester, 'map_$name', () => app.screen(page)),
  );

  void mark(MapOnScreen app, {double away = 0, int accuracyMeters = 20}) => app
      .controller
      .mark(pinAt(middle.moved(away, 120), accuracyMeters: accuracyMeters));

  /// So near that all places are on the screen.
  MapOnScreen near(MapOnScreen app) => app
    ..controller.moved(
      app.maps.first,
      MapCamera(
        latitude: middle.latitude,
        longitude: middle.longitude,
        zoom: 12.3,
      ),
    );

  picture('start', near(MapOnScreen(places: [...all, emergency])));
  {
    final app = MapOnScreen(places: all);
    mark(app);
    picture('here', near(app));
  }
  {
    final app = MapOnScreen(places: all);
    mark(app, away: 1400);
    picture('danger', near(app));
  }
  picture(
    'chosen',
    near(
      MapOnScreen(
        places: all,
        maps: [MapOnScreen.shownMap(madeOn: DateTime.utc(2026, 6, 20))],
      ),
    )..controller.choose(full, isOnScreen: true),
  );
  picture('without', MapOnScreen(maps: const [], places: [shelter, flood]));
  picture(
    'nothing',
    MapOnScreen(maps: const [], canReceive: false, hasSavedMaps: false),
  );

  MapOnScreen withCompass() {
    final app = MapOnScreen(places: [...all, emergency])
      ..headings = Stream<Heading>.multi(
        (events) => events.add((degrees: 20, isExact: true)),
      );
    mark(app);
    return app;
  }

  for (final (name, place) in [
    ('shelter', shelter),
    ('shelter_full', full),
    ('hazard', flood),
    ('emergency', emergency),
  ]) {
    picture(name, withCompass(), (tools) => PlacePage(place.id, tools: tools));
  }
  picture(
    'places',
    MapOnScreen(places: all, isLocked: true),
    (tools) => PlacesPage(tools: tools),
  );
  picture(
    'pin',
    near(MapOnScreen(places: all)),
    (tools) => PinPage(tools: tools, isHere: true),
  );
  testWidgets('pin_found', (tester) async {
    final app = near(MapOnScreen(places: all));
    final at = middle.moved(700, 300);
    await takePictures(
      tester,
      'map_pin_found',
      () => app.screen((tools) => PinPage(tools: tools)),
      act: () async {
        final button = find.byIcon(RescueIcons.here);
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump();
        await tester.pump();
        app.reader.find(
          measured(latitude: at.latitude, longitude: at.longitude),
        );
      },
    );
  });
  {
    final app = MapOnScreen(places: all);
    mark(app, accuracyMeters: 900);
    picture(
      'point',
      app,
      (tools) => PointPage(flood.point, tools: tools, isShared: true),
    );
  }
  picture(
    'find',
    MapOnScreen(),
    (_) => const FindPage(text: 'geo:0,0?q=Meskel+Square'),
  );
}

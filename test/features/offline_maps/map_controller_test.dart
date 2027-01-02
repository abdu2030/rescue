import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_map/map_look.dart';

import '../../support/fake_positions.dart';
import '../../support/map_on_screen.dart';

void main() {
  final noon = MapOnScreen.noon;
  final adama = MapOnScreen.shownMap(
    areaId: 'adama',
    name: 'Adama',
    frame: MapFrame(
      southWest: MapPoint(8.4, 39.1),
      northEast: MapPoint(8.7, 39.4),
      minZoom: 0,
      maxZoom: 15,
    ),
  );
  final addis = MapOnScreen.shownMap();

  MapController controllerOf(List<ShownMap> maps) {
    final controller = MapController(
      readMaps: () async => [...maps],
      clock: () => noon,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  MapArea areaOf(ShownMap map, {DateTime? withdrawnAt}) =>
      MapArea(id: map.areaId, active: map.edition, withdrawnAt: withdrawnAt);

  test('reads the maps again only when another one is there', () async {
    var reads = 0;
    final controller = MapController(
      readMaps: () async {
        reads++;
        return [addis];
      },
      clock: () => noon,
    );
    expect(controller.isLoading, isTrue);
    await controller.mapsChanged(const []);
    expect((reads, controller.isLoading), (1, false));
    await controller.mapsChanged([areaOf(addis)]);
    await controller.mapsChanged([areaOf(addis)]);
    expect(reads, 2);
    await controller.mapsChanged([areaOf(addis, withdrawnAt: noon)]);
    expect(reads, 3);
  });

  test('goes to the area in which the point is', () async {
    final controller = controllerOf([addis, adama]);
    await controller.refresh();
    expect(controller.map!.areaId, 'adama', reason: 'by name');
    final square = MapPoint(9.0105, 38.7613);
    controller.choosePoint(square);
    expect(controller.map!.areaId, 'addis');
    expect(controller.focus!.point, square);

    // No map shows Nairobi. The one on the screen stays where it is.
    controller.moved(
      controller.map!,
      const MapCamera(latitude: 9, longitude: 38.7, zoom: 12),
    );
    controller.choosePoint(MapPoint(-1.2864, 36.8172));
    expect(controller.map!.areaId, 'addis');
    expect(controller.focus, isNull);
    expect(controller.isOnMap(MapPoint(-1.2864, 36.8172)), isFalse);
  });

  test('a map that somebody moved does not jump back', () async {
    final controller = controllerOf([addis]);
    await controller.refresh();
    controller.choosePoint(MapPoint(9.0105, 38.7613));
    const camera = MapCamera(latitude: 9, longitude: 38.7, zoom: 12);
    controller.moved(addis, camera);
    expect(controller.focus, isNull);
    expect(controller.cameraOf(addis), same(camera));
    expect(controller.chosenPoint, isNotNull);
  });

  test('a point under the finger does not move the map', () async {
    final controller = controllerOf([addis]);
    await controller.refresh();
    controller.choosePoint(MapPoint(9.0105, 38.7613), isOnScreen: true);
    expect(controller.focus, isNull);
  });

  test('a danger that ended is nowhere any more', () {
    var now = noon;
    final controller = MapController(
      readMaps: () async => const [],
      clock: () => now,
    );
    addTearDown(controller.dispose);
    final flood = testPlace(
      id: 'place_flood',
      kind: PlaceKind.hazard,
      confirmedAt: noon,
      radiusMeters: 300,
      endsAt: noon.add(const Duration(hours: 1)),
    );
    controller
      ..showPlaces(KnownPlaces(places: [flood]))
      ..choose(flood);
    expect(controller.dangerAt(flood.point), flood);
    expect(controller.chosenPlace, flood);
    now = flood.endsAt!;
    expect(controller.places, isEmpty);
    expect(controller.placesOf((kind) => kind.isDanger), isEmpty);
    expect(controller.dangerAt(flood.point), isNull);
    expect(controller.chosenPlace, isNull);
  });

  test('a place that goes away is not chosen any more', () {
    final controller = controllerOf(const []);
    final road = testPlace(
      id: 'place_road',
      kind: PlaceKind.blockedRoad,
      confirmedAt: noon,
    );
    controller
      ..showPlaces(KnownPlaces(places: [road]))
      ..choose(road);
    expect(controller.chosenPlace, road);
    controller.showPlaces(const KnownPlaces());
    expect(controller.chosenPlace, isNull);
  });

  test('the nearest place is first, and the name without a position', () {
    final controller = controllerOf(const []);
    final here = MapPoint(9, 38.7);
    controller.showPlaces(
      KnownPlaces(
        places: [
          for (final (name, away) in [('C', 100.0), ('A', 900.0), ('B', 500.0)])
            testPlace(
              id: name,
              name: name,
              point: here.moved(away, 0),
              confirmedAt: noon,
            ),
        ],
      ),
    );
    List<String> names() => [
      for (final place in controller.placesOf((kind) => kind.isSafe))
        place.name,
    ];
    expect(names(), ['A', 'B', 'C']);
    expect(controller.nearest, isNull);
    controller.mark(pinAt(here, accuracyMeters: 10));
    expect(names(), ['C', 'B', 'A']);
    expect(controller.nearest!.name, 'C');
    controller.mark(null);
    expect(names(), ['A', 'B', 'C']);
  });
}

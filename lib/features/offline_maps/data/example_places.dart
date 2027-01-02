import '../../../core/position/map_point.dart';
import '../domain/map_place.dart';

/// Invented places for development, to see all kinds without a server.
List<MapPlace> examplePlaces(DateTime now) => [
  MapPlace(
    id: 'example_shelter',
    kind: PlaceKind.shelter,
    name: 'Invented school',
    point: MapPoint(9.0105, 38.7613),
    source: 'An invented organisation',
    confirmedAt: now.subtract(const Duration(minutes: 40)),
    shelter: ShelterState.open,
    freePlaces: 60,
    isExample: true,
  ),
  MapPlace(
    id: 'example_shelter_full',
    kind: PlaceKind.shelter,
    name: 'Invented hall',
    point: MapPoint(9.0252, 38.7469),
    source: 'An invented organisation',
    confirmedAt: now.subtract(const Duration(hours: 9)),
    shelter: ShelterState.full,
    isExample: true,
  ),
  MapPlace(
    id: 'example_hospital',
    kind: PlaceKind.hospital,
    name: 'Invented hospital',
    point: MapPoint(9.0197, 38.7525),
    source: 'An invented office',
    confirmedAt: now.subtract(const Duration(hours: 2)),
    isExample: true,
  ),
  MapPlace(
    id: 'example_hazard',
    kind: PlaceKind.hazard,
    name: 'Invented flood water',
    point: MapPoint(8.9981, 38.7869),
    source: 'An invented office',
    confirmedAt: now.subtract(const Duration(minutes: 15)),
    endsAt: now.add(const Duration(hours: 4)),
    radiusMeters: 400,
    isExample: true,
  ),
  MapPlace(
    id: 'example_road',
    kind: PlaceKind.blockedRoad,
    name: 'Invented bridge',
    point: MapPoint(9.0034, 38.7702),
    source: 'An invented organisation',
    confirmedAt: now.subtract(const Duration(hours: 1)),
    endsAt: now.add(const Duration(hours: 2)),
    isExample: true,
  ),
];

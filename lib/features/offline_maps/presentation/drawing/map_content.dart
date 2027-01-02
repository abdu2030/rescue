import 'dart:convert';

import '../../../../core/position/map_point.dart';
import '../../domain/map_place.dart';
import '../place_texts.dart';
import 'map_style.dart';

/// What is on the map now, as the GeoJSON of each source.
Map<String, String> mapContentOf({
  required List<MapPlace> places,
  required DateTime now,
  required String Function(MapPlace place) nameOf,
  MapPoint? here,
  MapPlace? chosenPlace,
  MapPoint? chosenPoint,
}) {
  Map<String, Object> feature(MapPlace place) => _at(place.point, {
    'id': place.id,
    'sign': signNameOf(place, now),
    'name': nameOf(place),
  });
  String those(bool Function(PlaceKind kind) areShown) => _all([
    for (final place in places)
      if (areShown(place.kind)) feature(place),
  ]);
  final chosen = chosenPlace?.point ?? chosenPoint;
  return {
    MapSources.areas: _all([
      for (final place in places)
        if (place.radiusMeters case final radius?) _circle(place.point, radius),
    ]),
    MapSources.safe: those((kind) => kind.isSafe),
    MapSources.dangers: those((kind) => kind.isDanger),
    MapSources.emergencies: those((kind) => kind == PlaceKind.emergency),
    MapSources.here: _all([if (here != null) _at(here)]),
    // It stays visible when it is in a group.
    MapSources.chosen: _all([
      if (chosenPlace != null)
        feature(chosenPlace)
      else if (chosenPoint != null)
        _at(chosenPoint, {'sign': 'point', 'name': ''}),
    ]),
    MapSources.way: _all([
      if (here != null && chosen != null)
        _feature('LineString', [_pair(here), _pair(chosen)]),
    ]),
  };
}

String _all(List<Object> features) =>
    jsonEncode({'type': 'FeatureCollection', 'features': features});

Map<String, Object> _at(
  MapPoint point, [
  Map<String, Object> properties = const {},
]) => _feature('Point', _pair(point), properties);

Map<String, Object> _circle(MapPoint middle, int radius) {
  const corners = 48;
  return _feature('Polygon', [
    [
      for (var i = 0; i <= corners; i++)
        _pair(middle.moved(radius.toDouble(), 360 / corners * (i % corners))),
    ],
  ]);
}

Map<String, Object> _feature(
  String type,
  Object coordinates, [
  Map<String, Object> properties = const {},
]) => {
  'type': 'Feature',
  'properties': properties,
  'geometry': {'type': type, 'coordinates': coordinates},
};

/// GeoJSON has the longitude first.
List<double> _pair(MapPoint point) => [point.longitude, point.latitude];

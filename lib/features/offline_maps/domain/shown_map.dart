import '../../../core/position/map_point.dart';
import 'map_edition.dart';

/// What a map file covers.
class MapFrame {
  const MapFrame({
    required this.southWest,
    required this.northEast,
    required this.minZoom,
    required this.maxZoom,
  });

  final MapPoint southWest;
  final MapPoint northEast;
  final int minZoom;
  final int maxZoom;

  bool contains(MapPoint point) =>
      point.latitudeE7 >= southWest.latitudeE7 &&
      point.latitudeE7 <= northEast.latitudeE7 &&
      point.longitudeE7 >= southWest.longitudeE7 &&
      point.longitudeE7 <= northEast.longitudeE7;

  MapPoint get middle => MapPoint(
    (southWest.latitude + northEast.latitude) / 2,
    (southWest.longitude + northEast.longitude) / 2,
  );
}

/// A checked map on this phone that the app can draw.
class ShownMap {
  const ShownMap({
    required this.edition,
    required this.path,
    required this.frame,
    this.isWithdrawn = false,
  });

  final MapEdition edition;

  /// Of the file. It never changes as long as the map is on the phone.
  final String path;
  final MapFrame frame;

  /// The server took it back. It may be wrong.
  final bool isWithdrawn;

  String get areaId => edition.areaId;
}

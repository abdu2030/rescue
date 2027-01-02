import 'dart:math';

/// The eight directions that people use in words.
enum CompassDirection {
  north,
  northEast,
  east,
  southEast,
  south,
  southWest,
  west,
  northWest;

  /// The one that is nearest to [degrees] from north over east.
  static CompassDirection nearest(double degrees) =>
      values[(degrees / 45).round() % values.length];
}

/// A point on the earth. The protocol has it in ten millionths of a degree, which
/// is about a centimetre, so that every phone writes the same number.
class MapPoint {
  const MapPoint.e7(this.latitudeE7, this.longitudeE7);

  MapPoint(double latitude, double longitude)
    : this.e7(_e7(latitude), _e7(longitude));

  static const _earthRadius = 6371008.8;
  static int _e7(double degrees) => (degrees * 1e7).round();

  final int latitudeE7;
  final int longitudeE7;

  double get latitude => latitudeE7 / 1e7;
  double get longitude => longitudeE7 / 1e7;

  /// In metres, in a straight line over the ground.
  double distanceTo(MapPoint other) {
    final (from, to) = (_radians(latitude), _radians(other.latitude));
    final up = sin((to - from) / 2);
    final along = sin(_radians(other.longitude - longitude) / 2);
    final part = up * up + cos(from) * cos(to) * along * along;
    return 2 * _earthRadius * asin(min(1, sqrt(part)));
  }

  /// In which direction somebody at this point has to look, in degrees from north
  /// over east, from 0 to under 360.
  double directionTo(MapPoint other) {
    final (from, to) = (_radians(latitude), _radians(other.latitude));
    final along = _radians(other.longitude - longitude);
    final degrees =
        atan2(
          sin(along) * cos(to),
          cos(from) * sin(to) - sin(from) * cos(to) * cos(along),
        ) *
        180 /
        pi;
    return (degrees + 360) % 360;
  }

  /// The point [metres] away in the direction [degrees].
  MapPoint moved(double metres, double degrees) {
    final way = metres / _earthRadius;
    final (from, turn) = (_radians(latitude), _radians(degrees));
    final to = asin(sin(from) * cos(way) + cos(from) * sin(way) * cos(turn));
    final along = atan2(
      sin(turn) * sin(way) * cos(from),
      cos(way) - sin(from) * sin(to),
    );
    final there = longitude + along * 180 / pi;
    return MapPoint(to * 180 / pi, (there + 540) % 360 - 180);
  }

  static double _radians(double degrees) => degrees * pi / 180;

  @override
  bool operator ==(Object other) =>
      other is MapPoint &&
      other.latitudeE7 == latitudeE7 &&
      other.longitudeE7 == longitudeE7;

  @override
  int get hashCode => Object.hash(latitudeE7, longitudeE7);

  @override
  String toString() => '$latitude, $longitude';
}

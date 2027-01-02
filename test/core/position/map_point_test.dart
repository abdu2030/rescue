import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/position/map_point.dart';

void main() {
  final square = MapPoint(9.0105, 38.7613);

  test('a point is the same number on every phone', () {
    expect(square.latitudeE7, 90105000);
    expect(square.longitudeE7, 387613000);
    expect(MapPoint(-9.01234567, -38.7).latitudeE7, -90123457);
    expect(square, const MapPoint.e7(90105000, 387613000));
    expect({square, const MapPoint.e7(90105000, 387613000)}, hasLength(1));
  });

  test('distances are right within half a percent', () {
    // One degree along a meridian, and along the equator.
    expect(MapPoint(9, 38).distanceTo(MapPoint(10, 38)), closeTo(111195, 556));
    expect(MapPoint(0, 38).distanceTo(MapPoint(0, 39)), closeTo(111195, 556));
    // Addis Ababa to Nairobi, as other maps say.
    expect(
      square.distanceTo(MapPoint(-1.2864, 36.8172)),
      closeTo(1163000, 6000),
    );
    expect(square.distanceTo(square), 0);
    // Over the line where the days begin.
    expect(
      MapPoint(0, 179.9).distanceTo(MapPoint(0, -179.9)),
      closeTo(22239, 111),
    );
  });

  test('a direction is the one in which somebody has to look', () {
    for (final (latitude, longitude, degrees, direction) in [
      (10.0, 38.0, 0.0, CompassDirection.north),
      (9.0, 39.0, 90.0, CompassDirection.east),
      (8.0, 38.0, 180.0, CompassDirection.south),
      (9.0, 37.0, 270.0, CompassDirection.west),
      (9.1, 38.1, 45.0, CompassDirection.northEast),
      (8.9, 37.9, 225.0, CompassDirection.southWest),
    ]) {
      final turn = MapPoint(9, 38).directionTo(MapPoint(latitude, longitude));
      expect((turn - degrees).abs() % 359, lessThan(1), reason: '$direction');
      expect(CompassDirection.nearest(turn), direction);
    }
  });

  test('each of the eight directions has the same share', () {
    for (final (degrees, direction) in [
      (22.4, CompassDirection.north),
      (22.6, CompassDirection.northEast),
      (337.4, CompassDirection.northWest),
      (337.6, CompassDirection.north),
      (359.9, CompassDirection.north),
    ]) {
      expect(CompassDirection.nearest(degrees), direction, reason: '$degrees');
    }
  });

  test('a way goes as far as it should, in every direction', () {
    for (final degrees in [0.0, 77.0, 180.0, 301.0]) {
      final there = square.moved(400, degrees);
      expect(square.distanceTo(there), closeTo(400, .1));
      expect(square.directionTo(there), closeTo(degrees, .1));
    }
    expect(MapPoint(0, 179.999).moved(1000, 90).longitude, lessThan(-179.9));
  });
}

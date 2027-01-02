import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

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

  group('a pin', () {
    test('reads only what the protocol allows', () {
      const good = {
        'latitudeE7': 90105000,
        'longitudeE7': 387613000,
        'accuracyMeters': 20,
        'source': 'pin',
      };
      expect(PinnedPoint.read(good)!.toJson(), good);
      for (final bad in [
        null,
        'here',
        {...good, 'source': 'gps'},
        {...good, 'latitudeE7': 900000001},
        {...good, 'longitudeE7': -1800000001},
        {...good, 'accuracyMeters': 0},
        {...good, 'accuracyMeters': 100001},
        {...good, 'accuracyMeters': 20.5},
        {...good, 'note': 'more'},
        {...good}..remove('source'),
      ]) {
        expect(PinnedPoint.read(bad), isNull, reason: '$bad');
      }
    });

    test('is as exact as the map is large', () {
      for (final (metersPerDot, accuracy) in [
        (.3, 10),
        (2.0, 44),
        (20.01, 441),
        (1000000.0, 100000),
      ]) {
        expect(
          PinnedPoint.chosen(square, metersPerDot: metersPerDot).accuracyMeters,
          accuracy,
        );
      }
    });

    test('that is rough gives no direction to what is near', () {
      PinnedPoint pin(int accuracy) =>
          PinnedPoint(square, accuracyMeters: accuracy);
      for (final (accuracy, away, isThere, isRough) in [
        (10, 9.0, true, false),
        (10, 11.0, false, false),
        (50, 49.0, true, false),
        (51, 20.0, false, true),
        (1500, 1240.0, false, true),
        (1500, 2990.0, false, true),
        (1500, 3010.0, false, false),
      ]) {
        final other = square.moved(away, 200);
        expect(
          (pin(accuracy).isAt(other), pin(accuracy).isTooRoughFor(other)),
          (isThere, isRough),
          reason: '$accuracy $away',
        );
      }
    });

    test('means the same place as one nearby', () {
      PinnedPoint pin(double away, int accuracy) =>
          PinnedPoint(square.moved(away, 90), accuracyMeters: accuracy);
      expect(pin(0, 10).meansSameAs(pin(99, 10)), isTrue);
      expect(pin(0, 10).meansSameAs(pin(101, 10)), isFalse);
      expect(pin(0, 400).meansSameAs(pin(409, 10)), isTrue);
      expect(pin(0, 400).meansSameAs(pin(411, 10)), isFalse);
    });
  });
}

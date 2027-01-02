import 'dart:math';

import 'map_point.dart';

/// A point that somebody chose on a map, and how exactly.
class PinnedPoint {
  const PinnedPoint(this.point, {required this.accuracyMeters});

  /// What a finger covers on a map with [metersPerDot].
  factory PinnedPoint.chosen(MapPoint point, {required double metersPerDot}) =>
      PinnedPoint(
        point,
        accuracyMeters: (_finger * metersPerDot).ceil().clamp(
          _exactest,
          leastExact,
        ),
      );

  /// Nobody meets a point better than this, and the map is not better either.
  static const _exactest = 10;
  static const leastExact = 100000;
  static const _finger = 22;

  /// Whoever is this near sees the place.
  static const _inSight = 50;

  /// Two people who mean the same house do not put a pin on the same metre.
  static const _sameWithin = 100;

  /// Null unless it is exactly as `docs/protocol/incident-changes-v1.md` says.
  static PinnedPoint? read(Object? json) => switch (json) {
    {
      'latitudeE7': final int latitude,
      'longitudeE7': final int longitude,
      'accuracyMeters': final int accuracy,
      'source': 'pin',
    }
        when json.length == 4 &&
            latitude.abs() <= 900000000 &&
            longitude.abs() <= 1800000000 &&
            accuracy >= 1 &&
            accuracy <= leastExact =>
      PinnedPoint(MapPoint.e7(latitude, longitude), accuracyMeters: accuracy),
    _ => null,
  };

  final MapPoint point;

  /// The place is not further away from [point].
  final int accuracyMeters;

  /// Somebody at this pin is at [other].
  bool isAt(MapPoint other) =>
      !isRough && point.distanceTo(other) <= accuracyMeters;

  /// The person can be on another side of [other] than this pin. Then a
  /// direction could lead away from it.
  bool isTooRoughFor(MapPoint other) =>
      isRough && point.distanceTo(other) < 2 * accuracyMeters;

  /// Whoever goes to [point] may not see the one who is there.
  bool get isRough => accuracyMeters > _inSight;

  bool meansSameAs(PinnedPoint other) =>
      point.distanceTo(other.point) <=
      max(_sameWithin, accuracyMeters + other.accuracyMeters);

  Map<String, Object> toJson() => {
    'latitudeE7': point.latitudeE7,
    'longitudeE7': point.longitudeE7,
    'accuracyMeters': accuracyMeters,
    'source': 'pin',
  };
}

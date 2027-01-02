import 'dart:math';

import '../protocol/message_envelope.dart';
import 'map_point.dart';

/// Where a position comes from. The names are the codes in a message.
enum PositionSource {
  /// The phone measured it with satellites.
  gps,

  /// The phone estimated it from the networks around it.
  network,

  /// Somebody chose it on a map.
  pin,
}

/// A point, and everything that says how far somebody can trust it. See
/// `docs/protocol/positions-v1.md`.
class Position {
  const Position(
    this.point, {
    required this.accuracyMeters,
    required this.capturedAt,
    this.source = PositionSource.pin,
    this.isRounded = false,
  });

  /// What a finger covers on a map with [metersPerDot].
  factory Position.chosen(
    MapPoint point, {
    required double metersPerDot,
    required DateTime at,
  }) => Position(
    point,
    accuracyMeters: (_finger * metersPerDot).ceil().clamp(
      _exactest,
      leastExact,
    ),
    capturedAt: at,
  );

  /// Nobody meets a point better than this, and the map is not better either.
  static const _exactest = 10;
  static const leastExact = 100000;
  static const _finger = 22;

  /// Whoever is this near sees the place.
  static const _inSight = 50;

  /// Two people who mean the same house do not put a pin on the same metre.
  static const _sameWithin = 100;

  /// What a rounded position says at least.
  static const roundedMeters = 500;

  /// The side of a square is 640 m, in ten millionths of a degree. From its
  /// middle, no corner is further away than [_toCorner].
  static const _square = 57556;
  static const _toCorner = 453;

  /// Null unless it is exactly as the protocol says.
  static Position? read(Object? json) => switch (json) {
    {
      'latitudeE7': final int latitude,
      'longitudeE7': final int longitude,
      'accuracyMeters': final int accuracy,
      'capturedAt': final Object time,
      'source': final Object name,
    }
        when latitude.abs() <= 900000000 &&
            longitude.abs() <= 1800000000 &&
            accuracy >= 1 &&
            accuracy <= leastExact =>
      switch ((
        readProtocolTimestamp(time),
        PositionSource.values.asNameMap()[name],
      )) {
        (final capturedAt?, final source?) when _hasOnly(json, source) =>
          Position(
            MapPoint.e7(latitude, longitude),
            accuracyMeters: accuracy,
            capturedAt: capturedAt,
            source: source,
            isRounded: json.containsKey('isRounded'),
          ),
        _ => null,
      },
    _ => null,
  };

  static bool _hasOnly(Map<Object?, Object?> json, PositionSource source) =>
      json.length == 5 ||
      json.length == 6 &&
          json['isRounded'] == true &&
          source != PositionSource.pin;

  final MapPoint point;

  /// The place is about this near to [point]. Android means with it that two of
  /// three measured positions are.
  final int accuracyMeters;

  /// When it was measured or chosen, which can be earlier than the message.
  final DateTime capturedAt;
  final PositionSource source;

  /// The person wanted to give it only roughly.
  final bool isRounded;

  bool get isMeasured => source != PositionSource.pin;

  /// Only about where it is, for somebody who does not want to say more.
  ///
  /// It is the middle of a square on the earth. Everybody in the square gets the
  /// same point each time, so many reports together do not say more than one.
  Position rounded() {
    if (isRounded) return this;
    int middle(int value, int side) =>
        (value / side).floor() * side + side ~/ 2;
    final latitude = middle(point.latitudeE7, _square);
    // A degree of longitude is shorter away from the equator.
    final shrinks = max(cos(latitude / 1e7 * pi / 180), .01);
    final longitude = middle(point.longitudeE7, (_square / shrinks).round());
    return Position(
      MapPoint.e7(
        latitude.clamp(-900000000, 900000000),
        longitude.clamp(-1800000000, 1800000000),
      ),
      accuracyMeters: (_toCorner + accuracyMeters).clamp(
        roundedMeters,
        leastExact,
      ),
      capturedAt: capturedAt,
      source: source,
      isRounded: true,
    );
  }

  /// Somebody at this position is at [other].
  bool isAt(MapPoint other) =>
      !isRough && point.distanceTo(other) <= accuracyMeters;

  /// The person can be on another side of [other] than this position. Then a
  /// direction could lead away from it.
  bool isTooRoughFor(MapPoint other) =>
      isRough && point.distanceTo(other) < 2 * accuracyMeters;

  /// Whoever goes to [point] may not see the one who is there.
  bool get isRough => accuracyMeters > _inSight;

  bool meansSameAs(Position other) =>
      point.distanceTo(other.point) <=
      max(_sameWithin, accuracyMeters + other.accuracyMeters);

  Map<String, Object> toJson() => {
    'latitudeE7': point.latitudeE7,
    'longitudeE7': point.longitudeE7,
    'accuracyMeters': accuracyMeters,
    'capturedAt': protocolTimestamp(capturedAt),
    'source': source.name,
    if (isRounded) 'isRounded': true,
  };

  @override
  bool operator ==(Object other) =>
      other is Position &&
      other.point == point &&
      other.accuracyMeters == accuracyMeters &&
      // A message keeps no smaller part of the time.
      other.capturedAt.millisecondsSinceEpoch ==
          capturedAt.millisecondsSinceEpoch &&
      other.source == source &&
      other.isRounded == isRounded;

  @override
  int get hashCode => Object.hash(point, accuracyMeters, source, isRounded);

  @override
  String toString() => '$point ± $accuracyMeters m, $capturedAt, $source';
}

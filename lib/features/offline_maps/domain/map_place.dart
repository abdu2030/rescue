import '../../../core/position/map_point.dart';
import '../../../core/protocol/unknown_time.dart';

/// What can be on the map.
enum PlaceKind {
  shelter,
  hospital,
  safePoint,
  hazard,
  blockedRoad,

  /// Only for members of an organisation who may see it.
  emergency;

  /// Somebody in danger can go there.
  bool get isSafe => this == shelter || this == safePoint || this == hospital;

  /// People stay away from it.
  bool get isDanger => this == hazard || this == blockedRoad;
}

enum ShelterState { open, full, closed }

/// Something on the map, as this phone knows it.
class MapPlace {
  const MapPlace({
    required this.id,
    required this.kind,
    required this.name,
    required this.point,
    required this.source,
    required this.confirmedAt,
    this.emergency,
    this.note,
    this.shelter,
    this.freePlaces,
    this.radiusMeters,
    this.accuracyMeters,
    this.endsAt,
    this.incidentType,
    this.sentPeople = 0,
    this.isDisputed = false,
    this.isPractice = false,
    this.isExample = false,
  });

  /// A shelter that was open this morning may be full now (MAP-009).
  static const confirmedFor = Duration(hours: 6);

  /// A clock that is a little slow is no reason to doubt.
  static const _slowClock = Duration(minutes: 10);

  final String id;
  final PlaceKind kind;
  final String name;
  final MapPoint point;

  /// Who says so.
  final String source;

  /// When somebody made sure of it the last time.
  final DateTime confirmedAt;

  /// Only for an emergency: which one, and of whom.
  final ({String organisationId, String incidentId})? emergency;
  final String? note;

  /// Only for a shelter.
  final ShelterState? shelter;

  /// Null when nobody counted them.
  final int? freePlaces;

  /// How far a hazard reaches around [point].
  final int? radiusMeters;

  /// How far from [point] it can be. Null when the source measured it.
  final int? accuracyMeters;

  /// After that it does not count any more. Null when it has no end.
  final DateTime? endsAt;

  /// The code of a kind of emergency. Only for an emergency.
  final String? incidentType;

  /// How many people an organisation sent there, as far as this person may know.
  /// Where they are now is on no map.
  final int sentPeople;

  /// Members put the same emergency at different places.
  final bool isDisputed;
  final bool isPractice;

  /// Invented, for people who build the app.
  final bool isExample;

  /// False also when the clock of this phone cannot be right.
  bool isConfirmedLately(DateTime now) {
    if (isUnknownTime(now)) return false;
    final age = now.difference(confirmedAt);
    return age < confirmedFor && age > -_slowClock;
  }

  /// A phone that does not know the time thinks it is earlier. So it leaves no
  /// warning out.
  bool hasEnded(DateTime now) => endsAt != null && !now.isBefore(endsAt!);

  /// Whether somebody can be sent there now. Nobody should walk to a closed door.
  bool get takesPeople => switch (kind) {
    PlaceKind.shelter => shelter == ShelterState.open,
    PlaceKind.hospital || PlaceKind.safePoint => true,
    _ => false,
  };
}

/// The place where somebody at [from] should go: the nearest one that takes people.
///
/// What was confirmed lately comes before what is nearer, when it is not more than
/// twice as far. It is never one inside of a hazard.
MapPlace? nearestSafePlace(
  Iterable<MapPlace> places,
  MapPoint from, {
  required DateTime now,
}) {
  final hazards = [
    for (final place in places)
      if (place.kind == PlaceKind.hazard && !place.hasEnded(now)) place,
  ];
  MapPlace? best;
  var bestWay = double.infinity;
  for (final place in places) {
    if (!place.takesPeople || hazards.any((it) => it.covers(place.point))) {
      continue;
    }
    final doubt = place.isConfirmedLately(now) ? 1 : 2;
    final way = from.distanceTo(place.point) * doubt;
    if (way < bestWay || way == bestWay && place.id.compareTo(best!.id) < 0) {
      (best, bestWay) = (place, way);
    }
  }
  return best;
}

extension HazardArea on MapPlace {
  /// Whether [other] is in it, or could be when it is only known [within] so many
  /// metres.
  bool covers(MapPoint other, {int within = 0}) =>
      radiusMeters != null && point.distanceTo(other) <= radiusMeters! + within;
}

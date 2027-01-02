import 'map_place.dart';

/// What this person may see on the map now.
class KnownPlaces {
  const KnownPlaces({
    this.places = const [],
    this.canReceive = false,
    this.checkedAt,
    this.isLocked = false,
  });

  final List<MapPlace> places;

  /// False when this version knows no server that it could believe.
  final bool canReceive;

  /// When this phone knew all public places of the server. Null when it does not.
  final DateTime? checkedAt;

  /// There is more, for whoever unlocks the account.
  final bool isLocked;
}

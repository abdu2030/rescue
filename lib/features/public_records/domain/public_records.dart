import '../../alerts/domain/public_alert.dart';
import '../../emergency_numbers/domain/entities/emergency_number.dart';
import '../../offline_maps/domain/map_edition.dart';
import '../../offline_maps/domain/map_place.dart';

/// What the server may change about the app. Nothing of it is about an SOS.
class ServiceSettings {
  const ServiceSettings({
    this.recordsEvery = const Duration(minutes: 15),
    this.changesEvery = const Duration(minutes: 5),
  });

  /// So a wrong value can neither silence a phone nor wear out its battery.
  static const shortest = Duration(minutes: 5);
  static const longest = Duration(days: 1);

  /// How often an open app asks for what everybody may know.
  final Duration recordsEvery;

  /// How often an open app asks the organisations of a member.
  final Duration changesEvery;
}

/// What this phone knows of what the server tells everybody.
class PublicRecords {
  const PublicRecords({
    this.alerts = const [],
    this.numbers = const [],
    this.maps = const [],
    this.places = const [],
    this.fetchedAt,
  });

  /// Also those that ended a short time ago.
  final List<PublicAlert> alerts;
  final List<EmergencyNumberList> numbers;

  /// The newest map of each area that the server has.
  final List<MapEdition> maps;

  /// What everybody may see on the map. Nothing that ended.
  final List<MapPlace> places;

  /// When the phone knew everything that the server had. Null when that was not
  /// so the last time.
  final DateTime? fetchedAt;
}

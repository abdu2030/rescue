import '../../../core/protocol/unknown_time.dart';

/// One version of the map of an area, as the server announced it in a signed
/// record. See `docs/protocol/map-packages-v1.md`.
class MapEdition {
  const MapEdition({
    required this.areaId,
    required this.name,
    required this.version,
    required this.madeOn,
    required this.endsOn,
    required this.bytes,
    required this.sha256,
    required this.path,
  });

  /// Only for the content of a record that was checked.
  factory MapEdition.fromJson(Map<String, Object?> json) => MapEdition(
    areaId: json['downloadId']! as String,
    name: json['name']! as String,
    version: json['version']! as int,
    madeOn: _dayIn(json['madeOn']),
    endsOn: _dayIn(json['endsOn']),
    bytes: json['bytes']! as int,
    sha256: json['sha256']! as String,
    path: json['path']! as String,
  );

  /// After that the person should get a newer one (MAP-005).
  static const oldAfter = Duration(days: 30);

  final String areaId;
  final String name;

  /// A higher number is a newer map.
  final int version;

  /// Since this day something may have changed in the area.
  final DateTime madeOn;

  /// The last day on which this map is still good enough to be loaded.
  final DateTime endsOn;
  final int bytes;

  /// Of the whole file, in hexadecimal digits.
  final String sha256;

  /// On the server that announced it.
  final String path;

  bool isOld(DateTime now) =>
      !isUnknownTime(now) && now.difference(madeOn) >= oldAfter;

  bool hasEnded(DateTime now) =>
      !isUnknownTime(now) && !now.isBefore(endsOn.add(const Duration(days: 1)));

  Map<String, Object?> toJson() => {
    'downloadId': areaId,
    'kind': 'map',
    'name': name,
    'version': version,
    'madeOn': _textOf(madeOn),
    'endsOn': _textOf(endsOn),
    'bytes': bytes,
    'sha256': sha256,
    'path': path,
  };

  static DateTime _dayIn(Object? text) => DateTime.parse('${text}T00:00:00Z');

  static String _textOf(DateTime day) => day.toIso8601String().substring(0, 10);
}

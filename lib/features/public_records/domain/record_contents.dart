import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/plain_text.dart';
import '../../alerts/domain/public_alert.dart';
import '../../emergency_numbers/domain/entities/emergency_number.dart';
import '../../offline_maps/domain/map_place.dart';
import '../../offline_maps/domain/map_point.dart';
import 'public_records.dart';

/// What a record is about, or null when this version does not know its kind, or
/// when something in its content is missing, unknown, or wrong. The server has the
/// same rules.
String? recordSubject(String payloadType, Object payload) =>
    payload is Map<String, Object?> ? _kinds[payloadType]?.call(payload) : null;

typedef _Content = Map<String, Object?>;
typedef _Check = bool Function(Object? value);

final Map<String, String? Function(_Content)> _kinds = {
  PayloadType.publicAlertIssued: (content) =>
      _has(content, _alert) ? 'alert/${content['alertId']}' : null,
  PayloadType.deviceRevoked: (content) =>
      _has(content, {'deviceId': _isLike(r'dev_[0-9a-f]{24}')})
      ? 'device/${content['deviceId']}'
      : null,
  PayloadType.emergencyNumbers: (content) =>
      _has(content, {
        'regionId': _isId('region'),
        'regionName': _isText(80),
        'numbers': _isList(20, (number) => _has(number, _number)),
      })
      ? 'numbers/${content['regionId']}'
      : null,
  // Settings that this version does not know are for a later one.
  PayloadType.serviceSettings: (_) => 'settings',
  PayloadType.dropPoint: (content) =>
      _has(content, _dropPoint) ? 'dropPoint/${content['dropPointId']}' : null,
  PayloadType.place: (content) =>
      _isPlace(content) ? 'place/${content['placeId']}' : null,
  PayloadType.download: (content) =>
      isMapOffer(content) || _has(content, _language)
      ? 'download/${content['downloadId']}'
      : null,
};

final _alert = <String, _Check>{
  'alertId': _isId('alert'),
  'category': _isNameOf(IncidentType.values),
  'source': _isNameOf(const [AlertSource.authority, AlertSource.organisation]),
  'sender': _isText(120),
  'regionId': _isId('region'),
  'area': _isText(120),
  'headline': _isText(120),
  'urgency': _isNameOf(AlertUrgency.values),
  'severity': _isNameOf(AlertSeverity.values),
  'certainty': _isNameOf(AlertCertainty.values),
  'steps': _isList(8, _isText(200)),
};

final _number = <String, _Check>{
  'service': _isNameOf(EmergencyService.values),
  // Some numbers with * or # change the settings of a phone.
  'number': _isLike(r'\+?[0-9]{2,15}'),
  'source': _isText(120),
  'isConfirmedByService': (value) => value is bool,
  'checkedOn': _isDay,
};

final _dropPoint = <String, _Check>{
  'dropPointId': _isId('drop'),
  'regionId': _isId('region'),
  'name': _isText(80),
  'directions': _isText(200),
  ..._point,
};

final _point = <String, _Check>{
  'latitudeE7': _isIn(-900000000, 900000000),
  'longitudeE7': _isIn(-1800000000, 1800000000),
};

final _place = <String, _Check>{
  'placeId': _isId('place'),
  // Not an emergency. Only members of an organisation may know where one is.
  'kind': _isNameOf(const [
    PlaceKind.shelter,
    PlaceKind.hospital,
    PlaceKind.safePoint,
    PlaceKind.hazard,
    PlaceKind.blockedRoad,
  ]),
  'regionId': _isId('region'),
  'name': _isText(80),
  ..._point,
  'source': _isText(120),
  'confirmedAt': _isTime,
};

bool _isPlace(_Content content) => _has(content, {
  ..._place,
  if (content.containsKey('note')) 'note': _isText(200),
  if (content['kind'] == PlaceKind.shelter.name) ...{
    'state': _isNameOf(ShelterState.values),
    // A full or closed shelter has no free places to count.
    if (content['state'] == ShelterState.open.name &&
        content.containsKey('freePlaces'))
      'freePlaces': _isIn(0, 100000),
  },
  if (content['kind'] == PlaceKind.hazard.name)
    'radiusMeters': _isIn(10, 50000),
});

final _file = <String, _Check>{
  'downloadId': _isId('download'),
  'name': _isText(80),
  'version': _isIn(1, 1000000),
  'bytes': _isIn(1, 1099511627776),
  'sha256': _isLike('[0-9a-f]{64}'),
  // Never to another server, and never out of the folder.
  'path': (value) => _isText(200)(value) && _path.hasMatch(value! as String),
};

final _map = <String, _Check>{
  ..._file,
  'kind': (value) => value == 'map',
  'madeOn': _isDay,
  'endsOn': _isDay,
};

final _language = <String, _Check>{
  ..._file,
  'kind': (value) => value == 'language',
  'language': _isLike('[a-z]{2,3}'),
  // Nobody may read a safety text that no person approved.
  'approvedBy': _isText(120),
};

final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _time = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$');
final _path = RegExp(r'^[a-z0-9-]+(/[a-z0-9-]+)*\.[a-z0-9]+$');

/// Exactly these fields, and each one good.
bool _has(Object? json, Map<String, _Check> fields) =>
    json is Map<String, Object?> &&
    json.length == fields.length &&
    fields.entries.every((field) => field.value(json[field.key]));

bool _isDay(Object? value) =>
    value is String &&
    _day.hasMatch(value) &&
    // A day that does not exist becomes another one.
    DateTime.parse('${value}T00:00:00Z').toIso8601String().startsWith(value);

bool _isTime(Object? value) =>
    value is String &&
    _time.hasMatch(value) &&
    DateTime.parse(value).toIso8601String() == value;

/// Whether the content of a download is a map, and not a language.
bool isMapOffer(Map<String, Object?> content) =>
    _has(content, _map) &&
    (content['madeOn']! as String).compareTo(content['endsOn']! as String) < 0;

_Check _isLike(String pattern) {
  final whole = RegExp('^(?:$pattern)\$');
  return (value) => value is String && whole.hasMatch(value);
}

_Check _isId(String prefix) => _isLike('${prefix}_[a-z0-9_]{1,60}');

_Check _isText(int most) =>
    (value) => isPlainLine(value, most: most);

_Check _isIn(int from, int to) =>
    (value) => value is int && value >= from && value <= to;

_Check _isNameOf(List<Enum> values) =>
    (value) => values.any((known) => known.name == value);

_Check _isList(int most, _Check isItem) =>
    (value) =>
        value is List<Object?> &&
        value.isNotEmpty &&
        value.length <= most &&
        value.every(isItem);

/// Only for a message with a [recordSubject].
PublicAlert alertIn(SignedMessage message) {
  final (:envelope, :payload) = message;
  final content = payload as _Content;
  T named<T extends Enum>(List<T> values, String field) =>
      values.byName(content[field]! as String);
  return PublicAlert(
    kind: named(IncidentType.values, 'category'),
    title: content['headline']! as String,
    area: content['area']! as String,
    source: named(AlertSource.values, 'source'),
    sender: content['sender']! as String,
    isSignatureChecked: true,
    urgency: named(AlertUrgency.values, 'urgency'),
    severity: named(AlertSeverity.values, 'severity'),
    certainty: named(AlertCertainty.values, 'certainty'),
    steps: List.unmodifiable((content['steps']! as List).cast<String>()),
    issuedAt: envelope.createdAt,
    endsAt: envelope.expiresAt,
    isPractice: envelope.isExercise,
  );
}

/// Only for a message with a [recordSubject].
MapPlace placeIn(SignedMessage message) {
  final (:envelope, :payload) = message;
  final content = payload as _Content;
  final kind = PlaceKind.values.byName(content['kind']! as String);
  final confirmedAt = DateTime.parse(content['confirmedAt']! as String);
  return MapPlace(
    id: content['placeId']! as String,
    kind: kind,
    name: content['name']! as String,
    point: MapPoint.e7(
      content['latitudeE7']! as int,
      content['longitudeE7']! as int,
    ),
    source: content['source']! as String,
    // Nobody can have made sure of it after it was published.
    confirmedAt: confirmedAt.isAfter(envelope.createdAt)
        ? envelope.createdAt
        : confirmedAt,
    note: content['note'] as String?,
    shelter: ShelterState.values.asNameMap()[content['state']],
    freePlaces: content['freePlaces'] as int?,
    radiusMeters: content['radiusMeters'] as int?,
    endsAt: kind.isDanger ? envelope.expiresAt : null,
    isPractice: envelope.isExercise,
  );
}

/// Only for a message with a [recordSubject].
EmergencyNumberList numbersIn(SignedMessage message) {
  final content = message.payload as _Content;
  return EmergencyNumberList(
    regionId: content['regionId']! as String,
    region: content['regionName']! as String,
    numbers: List.unmodifiable([
      for (final number in (content['numbers']! as List).cast<_Content>())
        EmergencyNumber(
          service: EmergencyService.values.byName(number['service']! as String),
          number: number['number']! as String,
          source: number['source']! as String,
          isConfirmedByService: number['isConfirmedByService']! as bool,
          checkedOn: DateTime.parse('${number['checkedOn']}T00:00:00Z'),
        ),
    ]),
  );
}

/// Every wrong or missing setting is the usual one.
ServiceSettings settingsIn(SignedMessage message) {
  final content = message.payload as _Content;
  Duration minutes(String name, Duration usual) => switch (content[name]) {
    final int value => Duration(
      minutes: value.clamp(
        ServiceSettings.shortest.inMinutes,
        ServiceSettings.longest.inMinutes,
      ),
    ),
    _ => usual,
  };
  const usual = ServiceSettings();
  return ServiceSettings(
    recordsEvery: minutes('recordsEveryMinutes', usual.recordsEvery),
    changesEvery: minutes('changesEveryMinutes', usual.changesEvery),
  );
}

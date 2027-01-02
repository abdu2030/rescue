import '../position/position.dart';
import 'message_envelope.dart';

/// How long a report may travel before phones stop passing it on.
const incidentLifetime = Duration(hours: 72);

/// What happened. The names are the codes in a report.
enum IncidentType {
  medical,
  fire,
  flood,
  buildingCollapse,
  violence,
  missingOrTrapped,
  road,
  powerOrGas,
  other,
}

/// How fast help is needed. The names are the codes in a report.
enum IncidentUrgency {
  lifeThreatening(MessagePriority.critical),
  high(MessagePriority.urgent),
  soon(MessagePriority.normal),
  information(MessagePriority.low);

  const IncidentUrgency(this.priority);

  final MessagePriority priority;
}

/// Whether the person who needs help can move. The names are the codes in an SOS.
enum PersonMobility { canMove, canMoveHurt, cannotMoveHurt, trapped }

/// Who may see a report. The names are the codes in a report.
enum IncidentVisibility { authorisedResponders, relayDevices, publicIfApproved }

/// Why the sender withdrew an incident that other phones may already have.
enum CancellationReason { mistake, noLongerNeeded, duplicate }

/// What a report says about its place: a position, the person's own words, both,
/// or neither. See `docs/protocol/positions-v1.md`.
class ReportedPlace {
  const ReportedPlace({
    this.words = '',
    this.position,
    this.isWithheld = false,
  });

  static const _withheld = 'withheld';

  /// Null when it is nothing of this kind.
  static ReportedPlace? read(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final words = json['description'];
    return ReportedPlace(
      words: words is String ? words : '',
      position: Position.read({...json}..remove('description')),
      isWithheld: json['source'] == _withheld,
    );
  }

  final String words;
  final Position? position;

  /// The person decided to give no position. So nobody waits for one.
  final bool isWithheld;

  bool get hasWords => words.trim().isNotEmpty;

  /// The person has said nothing about it.
  bool get isUnsaid => !hasWords && position == null && !isWithheld;

  ReportedPlace withWords(String words) =>
      ReportedPlace(words: words, position: position, isWithheld: isWithheld);

  ReportedPlace withPosition(Position? position, {bool isWithheld = false}) =>
      ReportedPlace(words: words, position: position, isWithheld: isWithheld);

  Map<String, Object?> toJson() => {
    if (position case final position?)
      ...position.toJson()
    else
      'source': isWithheld
          ? _withheld
          : hasWords
          ? 'reporterDescription'
          : 'unknown',
    if (hasWords) 'description': words.trim(),
  };

  @override
  bool operator ==(Object other) =>
      other is ReportedPlace &&
      other.words.trim() == words.trim() &&
      other.position == position &&
      other.isWithheld == isWithheld;

  @override
  int get hashCode => Object.hash(words.trim(), position, isWithheld);
}

/// The place in the person's own words. The phone never fills in a position that
/// it did not measure.
Map<String, Object?> describedLocation(String place) {
  final words = place.trim();
  return words.isEmpty
      ? const {'source': 'unknown'}
      : {'source': 'reporterDescription', 'description': words};
}

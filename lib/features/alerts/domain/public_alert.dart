import '../../../core/protocol/incident_payload.dart';

/// Who an alert is from.
enum AlertSource { authority, organisation, person }

/// How soon to do something. The names of this and the next two are the words of
/// the Common Alerting Protocol.
enum AlertUrgency { immediate, expected, future, past, unknown }

/// How bad it is.
enum AlertSeverity { extreme, severe, moderate, minor, unknown }

/// How sure it is.
enum AlertCertainty { observed, likely, possible, unlikely, unknown }

/// A warning to many people, with what to do about it.
class PublicAlert {
  const PublicAlert({
    required this.kind,
    required this.title,
    required this.area,
    required this.source,
    required this.sender,
    required this.isSignatureChecked,
    required this.urgency,
    required this.severity,
    required this.certainty,
    required this.steps,
    required this.issuedAt,
    required this.endsAt,
    this.replacedAt,
    this.isPractice = false,
    this.isExample = false,
  });

  final IncidentType kind;
  final String title;
  final String area;
  final AlertSource source;

  /// The name of the authority, organisation, or person.
  final String sender;

  /// True when this phone has checked that nobody changed the alert.
  final bool isSignatureChecked;
  final AlertUrgency urgency;
  final AlertSeverity severity;
  final AlertCertainty certainty;

  /// What to do now, the most important first.
  final List<String> steps;
  final DateTime issuedAt;
  final DateTime endsAt;

  /// When a newer alert or an all-clear took its place.
  final DateTime? replacedAt;

  /// Somebody wrote it for an exercise. Nothing of it is happening.
  final bool isPractice;

  /// Invented, to show what alerts look like.
  final bool isExample;

  /// Only then may it look official. Anybody can write "official" in a message,
  /// so the word of the sender is not enough.
  bool get isProvenOfficial =>
      source == AlertSource.authority &&
      isSignatureChecked &&
      !isPractice &&
      !isExample;

  bool get isDangerToLife =>
      severity == AlertSeverity.extreme || severity == AlertSeverity.severe;

  bool isActiveAt(DateTime now) => replacedAt == null && now.isBefore(endsAt);
}

/// A danger to life first, then the newest.
List<PublicAlert> activeAlerts(Iterable<PublicAlert> alerts, DateTime now) =>
    [
      for (final alert in alerts)
        if (alert.isActiveAt(now)) alert,
    ]..sort(
      (a, b) => a.isDangerToLife != b.isDangerToLife
          ? (a.isDangerToLife ? -1 : 1)
          : b.issuedAt.compareTo(a.issuedAt),
    );

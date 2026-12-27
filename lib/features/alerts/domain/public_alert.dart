import '../../../core/protocol/incident_payload.dart';

/// Who an alert is from.
enum AlertSource { authority, organisation, person }

/// A warning to many people, with what to do about it.
class PublicAlert {
  const PublicAlert({
    required this.kind,
    required this.title,
    required this.area,
    required this.source,
    required this.sender,
    required this.isSignatureChecked,
    required this.isDangerToLife,
    required this.certainty,
    required this.steps,
    required this.issuedAt,
    required this.endsAt,
    this.replacedAt,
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
  final bool isDangerToLife;

  /// How sure it is, in a few words, such as "Now, seen by teams".
  final String certainty;

  /// What to do now, the most important first.
  final List<String> steps;
  final DateTime issuedAt;
  final DateTime endsAt;

  /// When a newer alert or an all-clear took its place.
  final DateTime? replacedAt;

  /// Invented, to show what alerts look like.
  final bool isExample;

  /// Only then may it look official. Anybody can write "official" in a message,
  /// so the word of the sender is not enough.
  bool get isProvenOfficial =>
      source == AlertSource.authority && isSignatureChecked && !isExample;

  bool isActiveAt(DateTime now) => replacedAt == null && now.isBefore(endsAt);
}

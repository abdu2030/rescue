import '../../../../core/identifiers/short_code.dart';

/// A report or SOS that is stored on this phone. Says nothing about delivery.
class SavedIncident {
  const SavedIncident({
    required this.incidentId,
    required this.savedAt,
    required this.passOnFrom,
    required this.isExercise,
  });

  final String incidentId;
  final DateTime savedAt;

  /// The report stays on this phone at least until then.
  final DateTime passOnFrom;
  final bool isExercise;

  String get shortCode => shortCodeFor(incidentId);
}

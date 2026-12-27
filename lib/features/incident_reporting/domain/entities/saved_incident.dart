import '../../../../core/identifiers/short_code.dart';

/// A report or SOS that is stored on this phone. Says nothing about delivery.
class SavedIncident {
  const SavedIncident({
    required this.incidentId,
    required this.savedAt,
    required this.passOnFrom,
    required this.isExercise,
    this.batteryPercent,
  });

  final String incidentId;
  final DateTime savedAt;

  /// The report stays on this phone at least until then.
  final DateTime passOnFrom;
  final bool isExercise;

  /// The battery level that an SOS carries. Null when there is none in it.
  final int? batteryPercent;

  String get shortCode => shortCodeFor(incidentId);
}

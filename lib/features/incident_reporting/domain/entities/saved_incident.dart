import '../../../../core/identifiers/short_code.dart';
import '../../../../core/protocol/incident_payload.dart';

/// A report or SOS that is stored on this phone. Says nothing about delivery.
class SavedIncident {
  const SavedIncident({
    required this.incidentId,
    required this.waitsFor,
    required this.isExercise,
    this.batteryPercent,
    this.place = const ReportedPlace(),
  });

  final String incidentId;

  /// How long the report still stays on this phone at least.
  final Duration waitsFor;

  /// Whether it came after too many other reports. The few seconds in which an
  /// SOS can be taken back do not count.
  bool get waitsForTurn => waitsFor >= const Duration(minutes: 1);
  final bool isExercise;

  /// The battery level that an SOS carries. Null when there is none in it.
  final int? batteryPercent;

  /// What the first message of an SOS says about the place.
  final ReportedPlace place;

  String get shortCode => shortCodeFor(incidentId);
}

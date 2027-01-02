import '../core/position/position.dart';
import '../core/identifiers/short_code.dart';
import '../features/account/account.dart';
import '../features/offline_maps/offline_maps.dart';
import '../features/public_records/public_records.dart';
import '../features/shared_incidents/shared_incidents.dart';

/// What this person may see on the map, from all parts of the app that know a
/// place. The map itself knows nothing about organisations.
KnownPlaces placesToShow({
  required PublicRecordsController? records,
  required IncidentsController? incidents,
  required AccountController? account,
  required List<MapPlace> examples,
}) {
  final isMember = account?.account != null;
  // Everybody who takes the phone could see the map.
  final isLocked = isMember && account!.isLocked;
  return KnownPlaces(
    places: [
      ...?records?.records.places,
      if (isMember && !isLocked)
        for (final incident in incidents?.incidents ?? const <SharedIncident>[])
          ..._pinsOf(incident),
      ...examples,
    ],
    canReceive: records != null,
    checkedAt: records?.records.fetchedAt,
    isLocked: isLocked,
  );
}

/// Every pin that counts. Members can put the same emergency at different places.
Iterable<MapPlace> _pinsOf(SharedIncident incident) sync* {
  final answers = incident.picture.answersTo(IncidentQuestion.position);
  for (final answer in answers) {
    final pin = Position.read(answer.value)!;
    yield MapPlace(
      id: 'emergency/${answer.by.first.id}',
      kind: PlaceKind.emergency,
      name: shortCodeFor(incident.id),
      point: pin.point,
      accuracyMeters: pin.accuracyMeters,
      source: incident.organisation.organisationName,
      confirmedAt: answer.by
          .map((said) => said.writtenAt)
          .reduce((a, b) => a.isAfter(b) ? a : b),
      emergency: (
        organisationId: incident.organisation.organisationId,
        incidentId: incident.id,
      ),
      incidentType:
          incident.picture.known(IncidentQuestion.incidentType) as String?,
      sentPeople: incident.sentPeople,
      isDisputed: answers.length > 1,
    );
  }
}

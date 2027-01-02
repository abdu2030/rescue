import 'package:material_ui/material_ui.dart';

import '../../../core/position/map_point.dart';
import '../../../core/position/position.dart';
import '../../../design_system/components/sign_row.dart';
import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/distance_text.dart';
import '../../../l10n/texts.dart';
import '../domain/map_place.dart';

IconData kindIcon(PlaceKind kind) => switch (kind) {
  PlaceKind.shelter => RescueIcons.shelter,
  PlaceKind.hospital => RescueIcons.hospital,
  PlaceKind.safePoint => RescueIcons.safePlace,
  PlaceKind.hazard => RescueIcons.hazard,
  PlaceKind.blockedRoad => RescueIcons.blockedRoad,
  PlaceKind.emergency => RescueIcons.emergency,
};

IconData placeIcon(MapPlace place) => place.kind == PlaceKind.emergency
    ? RescueIcons.forIncident(place.incidentType)
    : kindIcon(place.kind);

/// Green only where somebody can go now.
RescueTone placeTone(MapPlace place) => switch (place.kind) {
  PlaceKind.emergency => RescueTone.forIncident(place.incidentType),
  PlaceKind.hazard || PlaceKind.blockedRoad => RescueTone.warning,
  _ => place.takesPeople ? RescueTone.safe : RescueTone.info,
};

/// The name of its picture on the map.
String signNameOf(MapPlace place, DateTime now) => switch (place.kind) {
  PlaceKind.emergency => emergencySignName(place.incidentType),
  PlaceKind.hazard || PlaceKind.blockedRoad => place.kind.name,
  _ => safeSignName(
    place.kind,
    isOpen: place.takesPeople,
    isDoubtful: !place.isConfirmedLately(now),
  ),
};

String safeSignName(
  PlaceKind kind, {
  required bool isOpen,
  required bool isDoubtful,
}) => '${kind.name}${isOpen ? '' : '-closed'}${isDoubtful ? '-doubtful' : ''}';

String emergencySignName(String? type) => 'emergency-${type ?? 'unknown'}';

String placeName(RescueLocalizations texts, MapPlace place) =>
    place.kind == PlaceKind.emergency
    ? texts.mapEmergency(
        texts.incidentType(place.incidentType ?? 'unknown'),
        place.name,
      )
    : place.name;

/// Whether somebody can go there, and whether anybody made sure of it lately
/// (MAP-009). Null when there is nothing to say.
SignState? placeState(RescueLocalizations texts, MapPlace place, DateTime now) {
  if (place.kind == PlaceKind.emergency) {
    return place.isDisputed
        ? SignState(
            texts.mapDiffer,
            icon: RescueIcons.merge,
            tone: RescueTone.warning,
          )
        : null;
  }
  // A warning counts until its end, also when nobody looks at it again.
  if (place.kind.isDanger) return null;
  final shelter = switch (place.shelter) {
    ShelterState.open => switch (place.freePlaces) {
      null => texts.mapShelterOpen,
      final count => texts.mapShelterPlaces(count),
    },
    ShelterState.full => texts.mapShelterFull,
    ShelterState.closed => texts.mapShelterClosed,
    null => null,
  };
  if (!place.isConfirmedLately(now)) {
    return SignState(
      shelter == null ? texts.mapNotLately : texts.mapStateNotLately(shelter),
      icon: RescueIcons.unknown,
      tone: RescueTone.warning,
    );
  }
  if (shelter == null) return null;
  return place.takesPeople
      ? SignState(shelter, icon: RescueIcons.done, tone: RescueTone.safe)
      : SignState(shelter, icon: RescueIcons.refused, tone: RescueTone.warning);
}

/// Where [point] is, seen from [here]. Null when nobody knows where that is.
String? wayText(RescueLocalizations texts, Position? here, MapPoint point) {
  if (here == null) return null;
  if (here.isAt(point)) return texts.mapHere;
  final distance = here.point.distanceTo(point);
  return here.isTooRoughFor(point)
      ? texts.mapWayRough(
          distanceText(texts, distance + here.accuracyMeters, roundsUp: true),
        )
      : texts.distanceWay(
          distanceText(texts, distance),
          CompassDirection.nearest(here.point.directionTo(point)).name,
        );
}

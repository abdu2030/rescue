import 'package:material_ui/material_ui.dart';

import '../core/position/position.dart';
import '../core/protocol/incident_payload.dart';
import 'distance_text.dart';
import 'texts.dart';
import 'time_text.dart';

/// How exact it is, and from when. Nobody can trust a place without both
/// (MAP-004).
String positionText(BuildContext context, Position position, DateTime now) => [
  positionWithin(context.texts, position),
  timeText(context, position.capturedAt, now),
].join('. ');

/// Everything that a report says about its place. Empty when it says nothing.
List<String> placeLines(
  BuildContext context,
  ReportedPlace place,
  DateTime now,
) => [
  if (place.hasWords) place.words.trim(),
  if (place.position case final position?) ...[
    positionTitle(context.texts, position),
    positionText(context, position, now),
  ] else if (place.isWithheld)
    context.texts.positionNone,
];

String positionWithin(RescueLocalizations texts, Position position) =>
    texts.positionWithin(
      distanceText(texts, position.accuracyMeters.toDouble(), roundsUp: true),
    );

String positionTitle(RescueLocalizations texts, Position position) =>
    position.isMeasured ? texts.positionYours : texts.positionPin;

String positionSource(RescueLocalizations texts, PositionSource source) =>
    switch (source) {
      PositionSource.gps => texts.positionFromGps,
      PositionSource.network => texts.positionFromNetwork,
      PositionSource.pin => texts.positionFromPin,
    };

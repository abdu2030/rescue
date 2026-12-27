import '../../../core/protocol/incident_payload.dart';
import '../../../l10n/texts.dart';

String urgencyText(RescueLocalizations texts, IncidentUrgency urgency) =>
    switch (urgency) {
      IncidentUrgency.lifeThreatening => texts.urgencyLifeThreatening,
      IncidentUrgency.high => texts.urgencyHigh,
      IncidentUrgency.soon => texts.urgencySoon,
      IncidentUrgency.information => texts.urgencyInformation,
    };

/// Short, for the list of choices.
String visibilityChoice(
  RescueLocalizations texts,
  IncidentVisibility visibility,
) => switch (visibility) {
  IncidentVisibility.authorisedResponders => texts.visibilityResponders,
  IncidentVisibility.relayDevices => texts.visibilityRelay,
  IncidentVisibility.publicIfApproved => texts.visibilityPublic,
};

String visibilityText(
  RescueLocalizations texts,
  IncidentVisibility visibility,
) => switch (visibility) {
  IncidentVisibility.authorisedResponders => texts.reviewVisibilityResponders,
  IncidentVisibility.relayDevices => texts.reviewVisibilityRelay,
  IncidentVisibility.publicIfApproved => texts.reviewVisibilityPublic,
};

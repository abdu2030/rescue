import 'package:material_ui/material_ui.dart';

import '../../../design_system/tokens/rescue_icons.dart';
import '../../../design_system/tokens/rescue_tone.dart';
import '../../../l10n/texts.dart';
import '../domain/entities/emergency_number.dart';

String serviceText(RescueLocalizations texts, EmergencyService service) =>
    switch (service) {
      EmergencyService.ambulance => texts.serviceAmbulance,
      EmergencyService.fire => texts.serviceFire,
      EmergencyService.police => texts.servicePolice,
    };

/// The colour of what the service helps with.
RescueTone serviceTone(EmergencyService service) => switch (service) {
  EmergencyService.ambulance => RescueTone.medical,
  EmergencyService.fire => RescueTone.fire,
  EmergencyService.police => RescueTone.violence,
};

IconData serviceIcon(EmergencyService service) => switch (service) {
  EmergencyService.ambulance => RescueIcons.medical,
  EmergencyService.fire => RescueIcons.fire,
  EmergencyService.police => RescueIcons.violence,
};

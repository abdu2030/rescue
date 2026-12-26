import 'package:material_ui/material_ui.dart';

import 'rescue_colors.dart';

enum RescueTone { critical, warning, safe, info }

extension RescueToneColor on RescueTone {
  Color get color => switch (this) {
    RescueTone.critical => RescueColors.critical,
    RescueTone.warning => RescueColors.warning,
    RescueTone.safe => RescueColors.safe,
    RescueTone.info => RescueColors.info,
  };
}

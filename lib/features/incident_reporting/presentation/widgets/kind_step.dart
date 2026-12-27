import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

/// The first question of a report. One tap answers it.
class KindStep extends StatelessWidget {
  const KindStep({super.key, required this.type, required this.onSelected});

  /// Null until the person has chosen.
  final IncidentType? type;
  final ValueChanged<IncidentType> onSelected;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      band: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(RescueSpace.edge),
            child: ScreenHeading(texts.typeHeading),
          ),
          SignGrid([
            for (final kind in IncidentType.values)
              Choice(
                kind == IncidentType.other
                    ? texts.typeOther
                    : texts.incidentType(kind.name),
                icon: RescueIcons.forIncident(kind.name),
                tone: RescueTone.forIncident(kind.name),
                isSelected: kind == type,
                onTap: () => onSelected(kind),
              ),
          ]),
        ],
      ),
      children: const [],
    );
  }
}

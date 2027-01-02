import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/position_choice.dart';

/// What an SOS says about where the person is. They decide it before the
/// emergency, so that the SOS does not have to ask.
class SosPositionPage extends StatelessWidget {
  const SosPositionPage({
    super.key,
    required this.choice,
    required this.onChoice,
  });

  final PositionChoice choice;
  final ValueChanged<PositionChoice> onChoice;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.sosPositionTitle,
      children: [
        Text(texts.sosPositionIntro),
        const SizedBox(height: RescueSpace.edge),
        Choices([
          _choice(
            PositionChoice.exact,
            texts.sosPositionExact,
            RescueIcons.here,
          ),
          _choice(
            PositionChoice.roughly,
            texts.sosPositionRoughly,
            RescueIcons.area,
          ),
          _choice(
            PositionChoice.none,
            texts.sosPositionNever,
            RescueIcons.noPosition,
          ),
        ]),
        const SizedBox(height: RescueSpace.edge),
        Text(texts.sosPositionHow),
      ],
    );
  }

  Choice _choice(PositionChoice choice, String label, IconData icon) => Choice(
    label,
    icon: icon,
    isSelected: choice == this.choice,
    onTap: () => onChoice(choice),
  );
}

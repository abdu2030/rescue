import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/position/position.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/position_choice.dart';
import '../../domain/position_finder.dart';
import '../../domain/position_tools.dart';
import 'position_state.dart';

/// Lets somebody choose what they say about where they are (MAP-003). Whoever
/// owns [search] has to build this again when it changes.
class PositionPart extends StatelessWidget {
  const PositionPart({
    super.key,
    required this.search,
    required this.tools,
    this.canWithhold = true,
    this.told,
    this.title,
  });

  final PositionSearch search;
  final PositionTools tools;

  /// False where the position was told already. Nobody can take it back.
  final bool canWithhold;

  /// What others can read already. It is shown instead of a newer one.
  final Position? told;

  /// Above a position. Null for the usual words.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RescueSpace.s,
      children: [
        Choices(columns: 2, [
          _choice(PositionChoice.exact, texts.positionExact, RescueIcons.here),
          _choice(
            PositionChoice.roughly,
            texts.positionRoughly,
            RescueIcons.area,
          ),
          _choice(PositionChoice.pin, texts.positionPin, RescueIcons.pin),
          if (canWithhold)
            _choice(
              PositionChoice.none,
              texts.positionNone,
              RescueIcons.noPosition,
            ),
        ]),
        switch (search.choice) {
          null => Text(texts.positionHint),
          PositionChoice.none => Text(texts.positionNoneNote),
          _ => PositionState(
            search,
            openSettings: tools.openSettings,
            told: told,
            title: title,
          ),
        },
      ],
    );
  }

  Choice _choice(PositionChoice choice, String label, IconData icon) => Choice(
    label,
    icon: icon,
    isSelected: search.choice == choice,
    onTap: () => unawaited(switch (choice) {
      PositionChoice.exact || PositionChoice.roughly => search.choose(choice),
      PositionChoice.pin => _pin(),
      PositionChoice.none => Future.sync(search.withhold),
    }),
  );

  Future<void> _pin() async {
    final chosen = await tools.choosePin(told ?? search.position);
    if (chosen != null) search.put(chosen);
  }
}

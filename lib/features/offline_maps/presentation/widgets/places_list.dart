import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/map_place.dart';
import '../map_tools.dart';
import '../pages/find_page.dart';
import 'mark_button.dart';
import 'place_row.dart';
import 'share_part.dart';

/// Everything that the map shows, as rows. It needs no map, and a screen reader
/// can read it.
class PlacesList extends StatelessWidget {
  const PlacesList({super.key, required this.tools});

  final MapTools tools;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final controller = tools.controller;
    final known = controller.known;
    List<Widget> part(String title, List<Widget> rows) => [
      if (rows.isNotEmpty) ...[
        SectionTitle(title),
        SignRows(children: rows),
        const SizedBox(height: RescueSpace.l),
      ],
    ];
    List<Widget> rows(bool Function(PlaceKind kind) areMeant) => [
      for (final place in controller.placesOf(areMeant))
        PlaceRow(place, tools: tools),
    ];
    final safe = rows((kind) => kind.isSafe);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Who reads from the top must not miss them.
        ...part(texts.mapDangers, rows((kind) => kind.isDanger)),
        ...part(texts.mapSafe, [
          ...safe,
          if (safe.isEmpty)
            SignRow(
              icon: RescueIcons.safePlace,
              title: texts.mapNoPlaces,
              details: [
                known.canReceive ? texts.mapNoPlacesNote : texts.mapNoServer,
              ],
            ),
        ]),
        ...part(texts.mapEmergencies, [
          if (known.isLocked)
            SignRow(
              icon: RescueIcons.lock,
              title: texts.mapLocked,
              details: [texts.mapLockedNote],
              onTap: tools.onUnlock,
            )
          else
            ...rows((kind) => kind == PlaceKind.emergency),
        ]),
        if (known.canReceive) ...[
          Text(switch (known.checkedAt) {
            null => texts.mapNotChecked,
            final time => texts.mapChecked(
              timeText(context, time, controller.now),
            ),
          }),
          const SizedBox(height: RescueSpace.m),
        ],
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.s,
          children: [
            if (controller.here case final here?) ...[
              HereLine(here, now: controller.now),
              MarkButton(tools: tools),
              ShareHereButton(here, tools: tools),
            ] else
              MarkButton(tools: tools),
            OutlinedButton.icon(
              onPressed: () => findPoint(tools),
              icon: const Icon(RescueIcons.pin),
              label: Text(texts.findTitle),
            ),
          ],
        ),
      ],
    );
  }
}

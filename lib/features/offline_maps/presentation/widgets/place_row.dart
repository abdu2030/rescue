import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/sign_row.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/map_place.dart';
import '../map_tools.dart';
import '../pages/place_page.dart';
import '../place_texts.dart';

/// One place of many. It opens its page.
class PlaceRow extends StatelessWidget {
  const PlaceRow(this.place, {super.key, required this.tools, this.label});

  final MapPlace place;
  final MapTools tools;

  /// Above everything else about it. What it is when null.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final controller = tools.controller;
    final now = controller.now;
    return SignRow(
      icon: placeIcon(place),
      tone: placeTone(place),
      title: placeName(texts, place),
      details: [
        label ?? texts.mapKind(place.kind.name),
        ?wayText(texts, controller.here, place.point),
        if (place.isPractice) texts.mapPractice,
        if (place.isExample) texts.mapExample,
      ],
      state: placeState(texts, place, now),
      note: texts.mapConfirmed(timeText(context, place.confirmedAt, now)),
      onTap: () => tools.open<void>(PlacePage(place.id, tools: tools)),
    );
  }
}

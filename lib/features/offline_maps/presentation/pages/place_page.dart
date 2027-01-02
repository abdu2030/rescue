import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/components/tone_sign.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/distance_text.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/map_place.dart';
import '../map_tools.dart';
import '../place_texts.dart';
import '../widgets/share_part.dart';
import '../widgets/show_button.dart';
import '../widgets/way_part.dart';

/// Everything that this phone knows about one place.
class PlacePage extends StatelessWidget {
  const PlacePage(this.placeId, {super.key, required this.tools});

  final String placeId;
  final MapTools tools;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tools.controller,
    builder: (context, _) => AgeBuilder(
      builder: (context) {
        final texts = context.texts;
        final place = tools.controller.place(placeId);
        return RescueDetailPage(
          title: texts.mapKind(place?.kind.name ?? 'other'),
          children: place == null
              ? [
                  InfoBand(
                    icon: RescueIcons.expired,
                    tone: RescueTone.info,
                    title: texts.mapGone,
                    body: texts.mapGoneNote,
                    isLive: true,
                  ),
                ]
              : _parts(context, place),
        );
      },
    ),
  );

  List<Widget> _parts(BuildContext context, MapPlace place) {
    final texts = context.texts;
    final now = tools.controller.now;
    final state = placeState(texts, place, now);
    final isEmergency = place.kind == PlaceKind.emergency;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.m,
        children: [
          ToneSign(
            icon: placeIcon(place),
            tone: placeTone(place),
            extent: ToneSign.largeSize,
          ),
          Expanded(child: ScreenHeading(placeName(texts, place))),
        ],
      ),
      const SizedBox(height: RescueSpace.m),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: RescueSpace.xs,
        children: [
          if (place.isPractice || place.isExample)
            SignStateLine(
              SignState(
                place.isExample ? texts.mapExample : texts.mapPractice,
                icon: RescueIcons.practice,
                tone: RescueTone.exercise,
              ),
            ),
          if (state != null) SignStateLine(state),
          Text(texts.mapConfirmed(timeText(context, place.confirmedAt, now))),
          if (place.endsAt case final end?)
            Text(texts.mapUntil(clockText(context, end, now))),
          if (place.radiusMeters case final radius?)
            Text(texts.mapReach(distanceText(texts, radius.toDouble()))),
          if (place.note case final note?) Text(note),
          Text(texts.mapSource(place.source)),
          if (place.sentPeople > 0) ...[
            Text(texts.mapSent(place.sentPeople)),
            Text(texts.mapSentNote),
          ],
        ],
      ),
      const SizedBox(height: RescueSpace.l),
      if (place.kind == PlaceKind.hazard) ...[
        InfoBand(
          icon: RescueIcons.hazard,
          tone: RescueTone.warning,
          title: texts.mapKind(place.kind.name),
          body: texts.mapKeepOut,
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      if (isEmergency) ...[
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => tools.onEmergency(place),
            child: Text(texts.mapOpenEmergency),
          ),
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      WayPart(place.point, tools: tools),
      const SizedBox(height: RescueSpace.l),
      ShowButton(
        place.point,
        tools: tools,
        onShow: () => tools.controller.choose(place),
      ),
      // Only members may know where an emergency is.
      if (!isEmergency)
        SharePart(
          place.point,
          tools: tools,
          label: texts.mapShare,
          name: placeName(texts, place),
        ),
    ];
  }
}

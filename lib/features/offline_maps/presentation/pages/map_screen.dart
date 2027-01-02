import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../../../core/protocol/unknown_time.dart';
import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/side_by_side.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/components/tone_sign.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/map_place.dart';
import '../../domain/shown_map.dart';
import '../controllers/map_controller.dart';
import '../drawing/map_content.dart';
import '../map_tools.dart';
import '../place_texts.dart';
import '../widgets/map_picture.dart';
import '../widgets/mark_button.dart';
import '../widgets/place_row.dart';
import '../widgets/places_list.dart';
import '../widgets/share_part.dart';
import 'places_page.dart';
import 'point_page.dart';

/// The saved map with everything that this person may see on it. It works without
/// internet, and without a map it still has the list.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.tools});

  final MapTools tools;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  /// The file that could not be drawn.
  String? _broken;

  MapTools get _tools => widget.tools;
  MapController get _controller => _tools.controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => AgeBuilder(builder: _page),
  );

  Widget _page(BuildContext context) {
    final map = _controller.map;
    if (map == null || map.path == _broken) return _withoutMap(context, map);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        // On a phone that lies on its side, both would be too low.
        final isLow = size.height < 360 && size.width > size.height;
        final panel = Material(
          color: Theme.of(context).colorScheme.surface,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: RescueSpace.edge),
            child: MovingInk(child: _panel(context)),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _age(context, map),
            Expanded(
              child: isLow
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _picture(context, map)),
                        Expanded(child: panel),
                      ],
                    )
                  : _picture(context, map),
            ),
            if (!isLow)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: size.height * .5),
                child: panel,
              ),
          ],
        );
      },
    );
  }

  Widget _withoutMap(BuildContext context, ShownMap? broken) {
    final texts = context.texts;
    if (_controller.isLoading) return const SizedBox.expand();
    final onMaps = _tools.onSavedMaps;
    return RescuePageScaffold(
      children: [
        if (broken == null)
          InfoBand(
            icon: RescueIcons.map,
            tone: RescueTone.info,
            title: texts.mapsNone,
            body: onMaps == null ? texts.mapNoServer : texts.mapsNoneNote,
          )
        else
          InfoBand(
            icon: RescueIcons.problem,
            tone: RescueTone.warning,
            title: texts.mapCannotDraw,
            body: texts.mapCannotDrawNote,
          ),
        if (onMaps != null) ...[
          const SizedBox(height: RescueSpace.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onMaps,
              icon: const Icon(RescueIcons.download),
              label: Text(broken == null ? texts.mapChoose : texts.mapsTitle),
            ),
          ),
        ],
        const SizedBox(height: RescueSpace.l),
        PlacesList(tools: _tools),
      ],
    );
  }

  /// How old the map is stands there always, not only when it is a problem
  /// (MAP-005).
  Widget _age(BuildContext context, ShownMap map) {
    final texts = context.texts;
    final theme = Theme.of(context);
    final (:text, :isProblem) = _ageOf(context, map);
    return Semantics(
      container: true,
      button: _tools.onSavedMaps != null,
      onTapHint: _tools.onSavedMaps == null ? null : texts.mapOpenSaved,
      child: Material(
        color: theme.colorScheme.surface,
        child: InkWell(
          onTap: _tools.onSavedMaps,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: RescueSpace.edge,
              vertical: RescueSpace.xs,
            ),
            child: Row(
              spacing: RescueSpace.s,
              children: [
                if (isProblem)
                  const ToneSign.mark(
                    icon: RescueIcons.warning,
                    tone: RescueTone.warning,
                  )
                else
                  const Icon(RescueIcons.downloaded, size: 20),
                Expanded(child: Text(text, style: theme.textTheme.titleSmall)),
                if (_tools.onSavedMaps != null) const Icon(RescueIcons.next),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ({String text, bool isProblem}) _ageOf(BuildContext context, ShownMap map) {
    final texts = context.texts;
    final now = _controller.now;
    final edition = map.edition;
    final name = edition.name;
    final days = now.difference(edition.madeOn).inDays;
    if (map.isWithdrawn) {
      return (text: texts.mapWithdrawn(name), isProblem: true);
    }
    if (isUnknownTime(now) || now.isBefore(edition.madeOn)) {
      final day = MaterialLocalizations.of(
        context,
      ).formatShortDate(edition.madeOn);
      return (text: texts.mapMadeOn(name, day), isProblem: false);
    }
    if (edition.hasEnded(now)) {
      return (text: texts.mapEnded(name, days), isProblem: true);
    }
    return edition.isOld(now)
        ? (text: texts.mapOld(name, days), isProblem: true)
        : (text: texts.mapAge(name, days), isProblem: false);
  }

  Widget _picture(BuildContext context, ShownMap map) {
    // A map that nobody sees must not use the memory and battery of the phone.
    if (!Visibility.of(context)) return const SizedBox.expand();
    final texts = context.texts;
    return MapPicture(
      map: map,
      draw: _tools.draw,
      content: mapContentOf(
        places: _controller.places,
        now: _controller.now,
        nameOf: (place) => placeName(texts, place),
        here: _controller.here?.point,
        chosenPlace: _controller.chosenPlace,
        chosenPoint: _controller.chosenPoint,
      ),
      start: _controller.cameraOf(map),
      focus: _controller.focus,
      onMoved: (camera) => _controller.moved(map, camera),
      onPressed: (press) => switch (press.id) {
        final id? when _controller.place(id) != null => _controller.choose(
          _controller.place(id)!,
          isOnScreen: true,
        ),
        _ => _controller.choosePoint(
          MapPoint(press.latitude, press.longitude),
          isOnScreen: true,
        ),
      },
      onFailed: () => setState(() => _broken = map.path),
      onAreas: _controller.maps.length < 2
          ? null
          : () => unawaited(_askForArea(context)),
    );
  }

  Future<void> _askForArea(BuildContext context) async {
    final texts = context.texts;
    final areaId = await askToChoose<String>(
      context,
      title: texts.mapAreas,
      note: texts.mapAreasNote,
      choices: {
        for (final map in _controller.maps) map.areaId: map.edition.name,
      },
      keepLabel: texts.mapEndChoice,
    );
    if (areaId != null) _controller.showArea(areaId);
  }

  Widget _panel(BuildContext context) {
    final texts = context.texts;
    final here = _controller.here;
    final place = _controller.chosenPlace;
    final point = _controller.chosenPoint;
    final hasChoice = place != null || point != null;
    final (danger, dangerTitle) = _dangerAt(texts, hasChoice ? null : here);
    final second = hasChoice
        ? OutlinedButton(
            onPressed: _controller.endChoice,
            child: Text(texts.mapEndChoice),
          )
        : MarkButton(tools: _tools);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (danger != null) ...[
          SignRow(
            icon: RescueIcons.hazard,
            tone: RescueTone.warning,
            title: dangerTitle,
            details: [danger.name, texts.mapKeepOut],
            onTap: () => _controller.choose(danger, isOnScreen: true),
          ),
        ],
        if (place != null) ...[
          PlaceRow(place, tools: _tools),
          if (place.kind == PlaceKind.hazard)
            Padding(
              padding: const EdgeInsets.only(top: RescueSpace.m),
              child: Text(texts.mapKeepOut),
            ),
        ] else if (point != null)
          SignRow(
            icon: RescueIcons.place,
            title: texts.mapPoint,
            details: [
              wayText(texts, _controller.here, point) ?? texts.mapWayUnknown,
            ],
            onTap: () => _tools.open<void>(PointPage(point, tools: _tools)),
          )
        else
          _nearest(context),
        if (here != null && !hasChoice)
          Padding(
            padding: const EdgeInsets.only(top: RescueSpace.s),
            child: HereLine(here, now: _controller.now),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: RescueSpace.m),
          child: SideBySide(
            words: [
              texts.mapAllPlaces,
              if (hasChoice)
                texts.mapEndChoice
              else if (here == null)
                texts.mapMark
              else
                texts.mapMarkAgain,
            ],
            children: [
              OutlinedButton(
                onPressed: () => _tools.open<void>(PlacesPage(tools: _tools)),
                child: Text(texts.mapAllPlaces),
              ),
              second,
            ],
          ),
        ),
        if (here != null && !hasChoice)
          Padding(
            padding: const EdgeInsets.only(bottom: RescueSpace.m),
            child: ShareHereButton(here, tools: _tools),
          ),
      ],
    );
  }

  /// At the chosen point, or at [here].
  (MapPlace?, String) _dangerAt(RescueLocalizations texts, Position? here) {
    if (_controller.chosenPoint case final point?) {
      return (_controller.dangerAt(point), texts.mapPointInDanger);
    }
    if (here == null) return (null, '');
    final around = _controller.dangerAt(here.point);
    return around != null
        ? (around, texts.mapInDanger)
        : (
            _controller.dangerAt(here.point, within: here.accuracyMeters),
            texts.mapMaybeInDanger,
          );
  }

  Widget _nearest(BuildContext context) {
    final texts = context.texts;
    if (_controller.here == null) {
      return Padding(
        padding: const EdgeInsets.only(top: RescueSpace.m),
        child: Text(texts.mapMarkNote),
      );
    }
    return switch (_controller.nearest) {
      null => SignRow(
        icon: RescueIcons.safePlace,
        title: texts.mapNoneOpen,
        details: [texts.mapNoneOpenNote],
      ),
      final place => PlaceRow(place, tools: _tools, label: texts.mapNearest),
    };
  }
}

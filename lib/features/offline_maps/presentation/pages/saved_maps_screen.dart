import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/byte_size.dart';
import '../../../../core/protocol/unknown_time.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/map_area.dart';
import '../../domain/map_downloads.dart';
import '../../domain/map_edition.dart';
import '../../domain/map_stock.dart';
import '../controllers/maps_controller.dart';

/// Size, age, and last day of each map, and how far it came (MAP-007).
class SavedMapsScreen extends StatefulWidget {
  const SavedMapsScreen({super.key, required this.controller});

  final MapsController controller;

  @override
  State<SavedMapsScreen> createState() => _SavedMapsScreenState();
}

class _SavedMapsScreenState extends State<SavedMapsScreen> {
  MapsController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.look();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => RescueDetailPage(
      title: context.texts.mapsTitle,
      children: _parts(context),
    ),
  );

  List<Widget> _parts(BuildContext context) {
    final texts = context.texts;
    final (saved, others) = (_controller.saved, _controller.others);
    return [
      if (_controller.hasFailed) ...[
        InfoBand(
          icon: RescueIcons.problem,
          tone: RescueTone.warning,
          title: texts.mapsStorage,
          body: texts.mapsStorageNote,
          isLive: true,
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      if (!_controller.isLoading) ...[
        InfoBand(
          icon: RescueIcons.info,
          tone: RescueTone.info,
          title: texts.mapsNotShown,
          body: texts.mapsNotShownNote,
        ),
        const SizedBox(height: RescueSpace.l),
        SectionTitle(texts.mapsOnPhone),
        SignRows(
          children: [
            for (final area in saved) _savedRow(context, area),
            if (saved.isEmpty)
              SignRow(
                icon: RescueIcons.map,
                title: texts.mapsNone,
                details: [texts.mapsNoneNote],
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.l),
        SectionTitle(texts.mapsMore),
        SignRows(
          children: [
            for (final area in others) _otherRow(context, area),
            if (others.isEmpty)
              _controller.knowsOffers
                  ? SignRow(icon: RescueIcons.done, title: texts.mapsNoMore)
                  : SignRow(
                      icon: RescueIcons.unknown,
                      title: texts.mapsUnknown,
                      details: [texts.mapsUnknownNote],
                    ),
          ],
        ),
      ],
      const SizedBox(height: RescueSpace.l),
      Text(texts.mapsHow),
    ];
  }

  Widget _otherRow(BuildContext context, MapArea area) {
    final texts = context.texts;
    return SignRow(
      icon: RescueIcons.map,
      title: area.name,
      details: _factsOf(context, area.update!),
      state: _refusedState(context, area),
      action: FilledButton.icon(
        onPressed: () => unawaited(_askToLoad(area)),
        icon: const Icon(RescueIcons.download),
        label: Text(area.refused == null ? texts.mapsSave : texts.mapsAgain),
      ),
    );
  }

  Widget _savedRow(BuildContext context, MapArea area) {
    final texts = context.texts;
    final active = area.active;
    final loading = area.loading;
    return SignRow(
      icon: RescueIcons.map,
      title: area.name,
      details: [
        ..._factsOf(context, active ?? loading!.edition),
        if (area.update case final update?)
          texts.mapsNewer(
            formatByteSize(update.bytes),
            _dayText(context, update.madeOn),
          ),
      ],
      state: active == null ? null : _activeState(context, area),
      note: switch (area.withdrawnAt) {
        null => null,
        final time => texts.mapsWithdrawnNote(
          _dayText(context, time.add(MapDownloads.keepsWithdrawnFor).toLocal()),
        ),
      },
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.s,
        children: [
          if (_refusedState(context, area) case final state?)
            SignStateLine(state),
          if (loading != null) ..._progress(context, area, loading),
          if (area.update != null)
            FilledButton.icon(
              onPressed: () => unawaited(_askToLoad(area)),
              icon: const Icon(RescueIcons.download),
              label: Text(
                area.refused == null ? texts.mapsUpdate : texts.mapsAgain,
              ),
            ),
          if (area.earlier case final earlier?)
            OutlinedButton(
              onPressed: () => unawaited(_askToGoBack(area, earlier)),
              child: Text(texts.mapsGoBack),
            ),
          if (active != null)
            OutlinedButton(
              onPressed: () => unawaited(_askToDelete(area)),
              child: Text(texts.mapsDelete),
            ),
        ],
      ),
    );
  }

  List<String> _factsOf(BuildContext context, MapEdition map) {
    final texts = context.texts;
    final now = _controller.now;
    final madeOn = _dayText(context, map.madeOn);
    return [
      texts.mapsSize(formatByteSize(map.bytes), map.version),
      if (isUnknownTime(now) || now.isBefore(map.madeOn))
        texts.mapsMadeOn(madeOn)
      else
        texts.mapsAge(now.difference(map.madeOn).inDays, madeOn),
      texts.mapsGoodUntil(_dayText(context, map.endsOn)),
    ];
  }

  SignState _activeState(BuildContext context, MapArea area) {
    final texts = context.texts;
    final now = _controller.now;
    SignState warning(String text) =>
        SignState(text, icon: RescueIcons.warning, tone: RescueTone.warning);
    final map = area.active!;
    if (area.withdrawnAt != null) return warning(texts.mapsWithdrawn);
    if (map.hasEnded(now)) return warning(texts.mapsEnded);
    if (map.isOld(now)) return warning(texts.mapsOld);
    return SignState(
      texts.mapsSaved,
      icon: RescueIcons.done,
      tone: RescueTone.safe,
    );
  }

  SignState? _refusedState(BuildContext context, MapArea area) =>
      switch (area.refused?.state) {
        null => null,
        MapState.damaged => SignState(
          context.texts.mapsDamaged,
          icon: RescueIcons.problem,
          tone: RescueTone.warning,
        ),
        _ => SignState(
          context.texts.mapsReturned,
          icon: RescueIcons.info,
          tone: RescueTone.info,
        ),
      };

  List<Widget> _progress(BuildContext context, MapArea area, StoredMap map) {
    final texts = context.texts;
    final (loaded, size) = (
      formatByteSize(map.loadedBytes),
      formatByteSize(map.edition.bytes),
    );
    final hold = area.hold;
    final text = switch (hold) {
      null when area.isChecking => texts.mapsChecking,
      null => texts.mapsLoading(loaded, size),
      MapHold.paused => texts.mapsPaused(loaded, size),
      MapHold.internet => texts.mapsWaitsInternet,
      MapHold.wifi => texts.mapsWaitsWifi,
      MapHold.battery => texts.mapsWaitsBattery,
      MapHold.room => texts.mapsWaitsRoom,
      MapHold.server => texts.mapsWaitsServer(
        clockText(
          context,
          _controller.nextTryAt ?? _controller.now,
          _controller.now,
        ),
      ),
      MapHold.turn => texts.mapsWaitsTurn,
    };
    final showsPart =
        hold != null && hold != MapHold.paused && map.loadedBytes > 0;
    return [
      LinearProgressIndicator(
        value: map.loadedBytes / map.edition.bytes,
        semanticsLabel: area.name,
      ),
      SignStateLine(
        SignState(
          text,
          icon: switch (hold) {
            null => RescueIcons.download,
            MapHold.paused => RescueIcons.pause,
            _ => RescueIcons.time,
          },
          tone: RescueTone.info,
        ),
      ),
      if (showsPart) Text(texts.mapsPart(loaded, size)),
      if (map.isRetry) Text(texts.mapsRetry),
      if (area.active != null) Text(texts.mapsKeepsOld),
      if (hold == MapHold.paused || hold == MapHold.server)
        FilledButton(
          onPressed: () => unawaited(_askToLoad(area)),
          child: Text(texts.mapsGoOn),
        )
      else if (hold == MapHold.wifi)
        FilledButton(
          onPressed: () => unawaited(_askToLoad(area)),
          child: Text(texts.mapsUseMobile),
        )
      else if (!area.isChecking)
        OutlinedButton(
          onPressed: () => unawaited(_controller.pause(area)),
          child: Text(texts.mapsPause),
        ),
      OutlinedButton(
        onPressed: () => unawaited(_controller.stop(area)),
        child: Text(texts.mapsStop),
      ),
    ];
  }

  /// Nobody pays for a map without knowing how large it is.
  Future<void> _askToLoad(MapArea area) async {
    if (!await _controller.wouldCostMoney) return _controller.load(area);
    if (!mounted) return;
    final texts = context.texts;
    final edition = area.loading?.edition ?? area.update!;
    final rest = edition.bytes - (area.loading?.loadedBytes ?? 0);
    final alsoMobile = await askToChoose<bool>(
      context,
      title: texts.mapsAskMobile(area.name),
      note: texts.mapsAskMobileNote(formatByteSize(rest)),
      choices: {true: texts.mapsAskMobileNow, false: texts.mapsAskMobileWait},
      keepLabel: texts.mapsAskMobileNo,
    );
    if (alsoMobile == null) return;
    await _controller.load(area, alsoMobile: alsoMobile);
  }

  Future<void> _askToGoBack(MapArea area, MapEdition earlier) async {
    final texts = context.texts;
    final isSure = await askToChoose<bool>(
      context,
      title: texts.mapsAskBack(_dayText(context, earlier.madeOn)),
      note: texts.mapsAskBackNote,
      choices: {true: texts.mapsAskBackYes},
      keepLabel: texts.mapsAskBackNo,
    );
    if (isSure ?? false) await _controller.goBack(area);
  }

  Future<void> _askToDelete(MapArea area) async {
    final texts = context.texts;
    final isSure = await askToChoose<bool>(
      context,
      title: texts.mapsAskDelete(area.name),
      note: texts.mapsAskDeleteNote,
      choices: {true: texts.mapsAskDeleteYes},
      keepLabel: texts.mapsAskDeleteNo,
    );
    if (isSure ?? false) await _controller.remove(area);
  }
}

/// With its year, because a map can be old.
String _dayText(BuildContext context, DateTime day) =>
    MaterialLocalizations.of(context).formatShortDate(day);

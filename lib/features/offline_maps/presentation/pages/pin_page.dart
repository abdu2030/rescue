import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_map/map_look.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/distance_text.dart';
import '../../../../l10n/texts.dart';
import '../../domain/map_point.dart';
import '../../domain/pinned_point.dart';
import '../controllers/map_controller.dart';
import '../drawing/map_content.dart';
import '../map_tools.dart';
import '../place_texts.dart';
import '../widgets/map_picture.dart';
import 'find_page.dart';

/// Lets somebody choose a point by moving the map below a cross. It ends with the
/// [PinnedPoint].
class PinPage extends StatefulWidget {
  const PinPage({
    super.key,
    required this.tools,
    this.start,
    this.isHere = false,
  });

  final MapTools tools;

  /// Where the cross begins.
  final MapPoint? start;

  /// The person says where they are.
  final bool isHere;

  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> {
  /// Worse than that, somebody searches too long for the right house.
  static const _exactEnough = 100;

  late final MapFocus? _focus = switch (widget.start) {
    null => null,
    final point => MapFocus(point),
  };
  MapCamera? _camera;
  bool _cannotDraw = false;

  PinnedPoint? get _pin {
    final camera = _camera;
    if (camera == null) return null;
    final around = 40075016.686 * cos(camera.latitude * pi / 180);
    return PinnedPoint.chosen(
      MapPoint(camera.latitude, camera.longitude),
      metersPerDot: around / (512 * pow(2, camera.zoom)),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.tools.controller,
    builder: (context, _) {
      final texts = context.texts;
      final controller = widget.tools.controller;
      final title = widget.isHere ? texts.pinHere : texts.mapPoint;
      final start = widget.start;
      final map =
          controller.maps
              .where((it) => start != null && it.frame.contains(start))
              .firstOrNull ??
          controller.map;
      if (map == null || _cannotDraw) {
        return RescueDetailPage(
          title: title,
          children: [
            Text(texts.pinNoMap),
            const SizedBox(height: RescueSpace.l),
            ..._others(context),
          ],
        );
      }
      return Scaffold(
        appBar: RescueAppBar(title),
        body: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: MapPicture(
                  map: map,
                  draw: widget.tools.draw,
                  content: mapContentOf(
                    places: controller.places,
                    now: controller.now,
                    nameOf: (place) => placeName(texts, place),
                    here: controller.here?.point,
                  ),
                  start: controller.cameraOf(map),
                  focus: _focus,
                  hasCross: true,
                  onMoved: (camera) => setState(() => _camera = camera),
                  onFailed: () => setState(() => _cannotDraw = true),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .6,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(RescueSpace.edge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: RescueSpace.s,
                    children: _panel(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _panel(BuildContext context) {
    final texts = context.texts;
    final pin = _pin;
    return [
      Text(texts.pinHow, style: Theme.of(context).textTheme.titleMedium),
      if (pin != null)
        Text(
          [
            texts.pinExact(distanceText(texts, pin.accuracyMeters.toDouble())),
            if (pin.accuracyMeters > _exactEnough) texts.pinCloser,
          ].join('. '),
        ),
      FilledButton(
        onPressed: pin == null ? null : () => Navigator.pop(context, pin),
        child: Text(texts.pinUse),
      ),
      ..._others(context),
    ];
  }

  List<Widget> _others(BuildContext context) {
    final texts = context.texts;
    return [
      OutlinedButton(
        onPressed: () => unawaited(_type(context)),
        child: Text(texts.pinType),
      ),
      if (widget.isHere) ...[
        if (widget.tools.controller.here != null)
          OutlinedButton(
            onPressed: () {
              widget.tools.controller.mark(null);
              Navigator.pop(context);
            },
            child: Text(texts.pinRemove),
          ),
        Text(texts.pinHereNote),
      ],
    ];
  }

  Future<void> _type(BuildContext context) async {
    final point = await widget.tools.open<MapPoint>(const FindPage());
    if (point == null || !context.mounted) return;
    // Whoever has the numbers knows them exactly.
    Navigator.pop(context, PinnedPoint(point, accuracyMeters: 10));
  }
}

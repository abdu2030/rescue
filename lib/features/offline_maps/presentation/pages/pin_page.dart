import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_map/map_look.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/distance_text.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/shown_map.dart';
import '../controllers/map_controller.dart';
import '../drawing/map_content.dart';
import '../map_tools.dart';
import '../place_texts.dart';
import '../widgets/map_picture.dart';
import 'find_page.dart';

/// Lets somebody choose a point by moving the map below a cross. It ends with the
/// [Position].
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

  late MapFocus? _focus = switch (widget.start) {
    null => null,
    final point => MapFocus(point),
  };
  MapCamera? _camera;
  bool _cannotDraw = false;
  late final PositionSearch _search = widget.tools.position.finder.search(
    onChanged: () => setState(_follow),
  );

  /// The cross goes where the phone is, until the person moves it away.
  bool _isFollowing = false;
  bool _isFlying = false;

  Position? get _found => _isFollowing ? _search.position : null;

  /// Always what is below the cross, or will be there in a moment. Somebody can
  /// stop the map on its way.
  Position? get _chosen => switch (_found) {
    final found? when _isFlying || _pin == null || _isAtCross(found) => found,
    _ => _pin,
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _find() {
    _isFollowing = true;
    unawaited(_search.measure(PositionChoice.exact));
  }

  void _follow() {
    final found = _found;
    if (found == null || found.point == _focus?.point) return;
    _focus = MapFocus(found.point);
    _isFlying = _camera != null && (_map?.frame.contains(found.point) ?? false);
  }

  void _moved(MapCamera camera) {
    setState(() => _camera = camera);
    final found = _found;
    if (_isFlying || found == null) {
      _isFlying = false;
    } else if (!_isAtCross(found)) {
      setState(() => _isFollowing = false);
      _search.finish();
    }
  }

  /// As near as somebody can see it.
  bool _isAtCross(Position found) =>
      11 * _pin!.point.distanceTo(found.point) <= _pin!.accuracyMeters;

  /// The one that shows where the person looks.
  ShownMap? get _map {
    final controller = widget.tools.controller;
    final point = _found?.point ?? widget.start;
    return controller.maps
            .where((it) => point != null && it.frame.contains(point))
            .firstOrNull ??
        controller.map;
  }

  Position? get _pin {
    final camera = _camera;
    if (camera == null) return null;
    final around = 40075016.686 * cos(camera.latitude * pi / 180);
    return Position.chosen(
      MapPoint(camera.latitude, camera.longitude),
      metersPerDot: around / (512 * pow(2, camera.zoom)),
      at: widget.tools.controller.now,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.tools.controller,
    builder: (context, _) {
      final texts = context.texts;
      final controller = widget.tools.controller;
      final title = widget.isHere ? texts.pinHere : texts.mapPoint;
      final map = _map;
      if (map == null || _cannotDraw) {
        return RescueDetailPage(
          title: title,
          children: [
            Text(texts.pinNoMap),
            const SizedBox(height: RescueSpace.l),
            ..._ownPosition(context),
            const SizedBox(height: RescueSpace.s),
            if (_found != null) ...[
              _use(context, _found),
              const SizedBox(height: RescueSpace.s),
            ],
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
                  onMoved: _moved,
                  onFailed: () => setState(() => _cannotDraw = true),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .6,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(RescueSpace.edge),
                  child: MovingInk(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: RescueSpace.s,
                      children: _panel(context),
                    ),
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
    final chosen = _chosen;
    return [
      Text(texts.pinHow, style: Theme.of(context).textTheme.titleMedium),
      ..._ownPosition(context),
      if (chosen != null && !chosen.isMeasured)
        Text(
          [
            texts.pinExact(
              distanceText(texts, chosen.accuracyMeters.toDouble()),
            ),
            if (chosen.accuracyMeters > _exactEnough) texts.pinCloser,
          ].join('. '),
        ),
      _use(context, chosen),
      ..._others(context),
    ];
  }

  Widget _use(BuildContext context, Position? position) => FilledButton(
    onPressed: position == null ? null : () => Navigator.pop(context, position),
    child: Text(context.texts.pinUse),
  );

  /// It measures only after somebody pressed this (MAP-006).
  List<Widget> _ownPosition(BuildContext context) => [
    if (_isFollowing)
      PositionState(_search, openSettings: widget.tools.position.openSettings)
    else
      OutlinedButton.icon(
        onPressed: _find,
        icon: const Icon(RescueIcons.here),
        label: Text(context.texts.pinFind),
      ),
  ];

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
    Navigator.pop(
      context,
      Position(
        point,
        accuracyMeters: 10,
        capturedAt: widget.tools.controller.now,
      ),
    );
  }
}

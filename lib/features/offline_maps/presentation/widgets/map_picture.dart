import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_map/map_look.dart';

import '../../../../core/position/map_point.dart';
import '../../../../design_system/tokens/map_colors.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/texts.dart';
import '../../domain/shown_map.dart';
import '../controllers/map_controller.dart';
import '../drawing/map_signs.dart';
import '../drawing/map_style.dart';

/// One saved map with its buttons. It knows nothing about places.
class MapPicture extends StatefulWidget {
  const MapPicture({
    super.key,
    required this.map,
    required this.draw,
    required this.content,
    required this.onMoved,
    required this.onFailed,
    this.start,
    this.focus,
    this.onPressed,
    this.hasCross = false,
    this.onAreas,
  });

  final ShownMap map;
  final MapDrawer draw;

  /// The GeoJSON of each source.
  final Map<String, String> content;

  /// Null to begin with the whole area.
  final MapCamera? start;

  /// The map goes there when it is another one than before.
  final MapFocus? focus;
  final ValueChanged<MapCamera> onMoved;
  final ValueChanged<MapPress>? onPressed;
  final VoidCallback onFailed;

  /// Marks the middle, for somebody who chooses a point.
  final bool hasCross;

  /// Null when there is only one.
  final VoidCallback? onAreas;

  @override
  State<MapPicture> createState() => _MapPictureState();
}

class _MapPictureState extends State<MapPicture> {
  /// A street fills the screen.
  static const _nearest = 18.0;

  /// Names of streets can be read.
  static const _near = 15.0;

  MapHand? _hand;
  MapCamera? _camera;
  MapFocus? _seen;

  MapFrame get _frame => widget.map.frame;

  @override
  void didUpdateWidget(MapPicture old) {
    super.didUpdateWidget(old);
    if (widget.map.path != old.map.path) {
      _hand = null;
      _camera = null;
    }
    _goToFocus();
  }

  void _goToFocus() {
    final focus = widget.focus;
    final hand = _hand;
    if (focus == null || focus == _seen || hand == null) return;
    _seen = focus;
    _go(
      focus.point,
      zoom: focus.zoom ?? max(_near, _camera?.zoom ?? 0),
      turn: _camera?.turn ?? 0,
    );
  }

  void _go(MapPoint point, {required double zoom, double turn = 0}) {
    final camera = MapCamera(
      latitude: point.latitude,
      longitude: point.longitude,
      zoom: zoom.clamp(0, _nearest),
      turn: turn,
    );
    // Two quick taps count twice.
    _camera = camera;
    unawaited(_hand?.moveTo(camera));
  }

  void _zoom(double by) {
    final camera = _camera;
    if (camera == null) return;
    _go(
      MapPoint(camera.latitude, camera.longitude),
      zoom: camera.zoom + by,
      turn: camera.turn,
    );
  }

  void _press(MapPress press) {
    if (press.isGroup) {
      final camera = _camera!;
      _go(
        MapPoint(press.latitude, press.longitude),
        zoom: camera.zoom + 2,
        turn: camera.turn,
      );
    } else {
      widget.onPressed?.call(press);
    }
  }

  /// At which zoom the whole width of the area is on a screen of [width].
  double _wholeArea(double width) {
    final degrees = _frame.northEast.longitude - _frame.southWest.longitude;
    return log(width * 360 / (512 * degrees)) / ln2;
  }

  MapCamera _begin(double whole) {
    final focus = widget.focus;
    if (focus != null && focus != _seen && _frame.contains(focus.point)) {
      _seen = focus;
      return MapCamera(
        latitude: focus.point.latitude,
        longitude: focus.point.longitude,
        zoom: focus.zoom ?? _near,
      );
    }
    _seen = focus;
    final middle = _frame.middle;
    return widget.start ??
        MapCamera(
          latitude: middle.latitude,
          longitude: middle.longitude,
          zoom: whole + .5,
        );
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final whole = _wholeArea(
          constraints.maxWidth,
        ).clamp(_frame.minZoom.toDouble(), _near);
        final start = _camera ??= _begin(whole);
        final isTurned = ((_camera!.turn + 180) % 360 - 180).abs() > 1;
        return Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label: texts.mapPicture,
              container: true,
              excludeSemantics: true,
              child: KeyedSubtree(
                key: ValueKey(widget.map.path),
                child: widget.draw(
                  MapLook(
                    style: mapStyleOf(
                      widget.map,
                      colors: MapColors.of(context),
                      textScale:
                          MediaQuery.textScalerOf(context).scale(10) / 10,
                      isEthiopicFirst:
                          Localizations.localeOf(context).languageCode == 'am',
                    ),
                    signs: mapSignsOf(colors),
                    pressable: widget.onPressed == null
                        ? const []
                        : MapSources.pressable,
                    content: widget.content,
                    start: start,
                    limits: MapLimits(
                      north: _frame.northEast.latitude,
                      east: _frame.northEast.longitude,
                      south: _frame.southWest.latitude,
                      west: _frame.southWest.longitude,
                      minZoom: max(whole - 1, 0),
                      maxZoom: _nearest,
                    ),
                  ),
                  MapFollower(
                    onReady: (hand) {
                      _hand = hand;
                      _goToFocus();
                    },
                    onMoved: (camera) {
                      setState(() => _camera = camera);
                      widget.onMoved(camera);
                    },
                    onPressed: _press,
                    onFailed: (_) => widget.onFailed(),
                  ),
                ),
              ),
            ),
            if (widget.hasCross)
              const IgnorePointer(child: CustomPaint(painter: _Cross())),
            PositionedDirectional(
              top: RescueSpace.s,
              end: RescueSpace.s,
              child: Column(
                spacing: RescueSpace.s,
                children: [
                  _MapButton(
                    RescueIcons.more,
                    label: texts.mapCloser,
                    onPressed: () => _zoom(1),
                  ),
                  _MapButton(
                    RescueIcons.fewer,
                    label: texts.mapFurther,
                    onPressed: () => _zoom(-1),
                  ),
                  if (isTurned)
                    _MapButton(
                      RescueIcons.compass,
                      label: texts.mapNorth,
                      onPressed: () => _go(
                        MapPoint(_camera!.latitude, _camera!.longitude),
                        zoom: _camera!.zoom,
                      ),
                    ),
                  if (widget.onAreas case final onAreas?)
                    _MapButton(
                      RescueIcons.map,
                      label: texts.mapAreas,
                      onPressed: onAreas,
                    ),
                ],
              ),
            ),
            // The licence of the map asks for it, without a tap.
            PositionedDirectional(
              bottom: 0,
              start: 0,
              child: ColoredBox(
                color: colors.surface,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: RescueSpace.xs,
                  ),
                  child: Text(
                    texts.mapCredit,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton(this.icon, {required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        backgroundColor: colors.surface,
        foregroundColor: colors.primary,
        side: BorderSide(color: colors.outline, width: RescueRule.frame),
        shape: const RoundedRectangleBorder(
          borderRadius: RescueCorner.pressable,
        ),
      ),
    );
  }
}

/// Open in the middle, so that the point itself can be seen.
class _Cross extends CustomPainter {
  const _Cross();

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    for (final (color, width) in [
      (RescueColors.paper, 7.0),
      (RescueColors.ink, 3.0),
    ]) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      for (final side in const [
        Offset(1, 0),
        Offset(-1, 0),
        Offset(0, 1),
        Offset(0, -1),
      ]) {
        canvas.drawLine(middle + side * 6, middle + side * 24, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Cross old) => false;
}

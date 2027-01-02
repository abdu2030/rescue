import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rescue/design_system/tokens/map_colors.dart';
import 'package:rescue_map/map_look.dart';

/// A map without Android. The roads are invented, but every sign, line, and area
/// is where the app put it, with the picture that the app named.
///
/// Signs never become groups here, because that is the work of MapLibre.
class DrawnMap extends StatefulWidget {
  const DrawnMap(this.look, this.follower, {super.key});

  final MapLook look;
  final MapFollower follower;

  @override
  State<DrawnMap> createState() => DrawnMapState();
}

class DrawnMapState extends State<DrawnMap> implements MapHand {
  late MapCamera camera = widget.look.start;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.follower.onReady(this);
      widget.follower.onMoved(camera);
    });
  }

  /// True while the map of a test does not move by itself.
  bool isSlow = false;

  @override
  Future<void> moveTo(MapCamera camera) async {
    // Android answers later, when the map stands still again.
    await null;
    if (!mounted || isSlow) return;
    setState(() => this.camera = camera);
    widget.follower.onMoved(camera);
  }

  /// The features of a source, as the app wrote them.
  List<Map<String, Object?>> featuresOf(String source) =>
      _featuresOf(widget.look, source);

  /// As a finger on the sign of the place with this [id].
  void press(String id) {
    for (final source in widget.look.content.keys) {
      for (final feature in featuresOf(source)) {
        if ((feature['properties']! as Map)['id'] != id) continue;
        final [longitude as double, latitude as double] =
            (feature['geometry']! as Map)['coordinates'] as List;
        widget.follower.onPressed(
          MapPress(latitude: latitude, longitude: longitude, id: id),
        );
        return;
      }
    }
    throw StateError('$id is not on the map');
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Painter(widget.look, camera, MapColors.of(context)),
    child: const SizedBox.expand(),
  );
}

List<Map<String, Object?>> _featuresOf(MapLook look, String source) =>
    ((jsonDecode(look.content[source]!) as Map)['features'] as List).cast();

class _Painter extends CustomPainter {
  _Painter(this.look, this.camera, this.colors);

  final MapLook look;
  final MapCamera camera;
  final MapColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPaint(Paint()..color = colors.land);
    _roads(canvas, size);
    Offset at(Object? pair) => _onScreen(pair! as List, size);

    for (final MapEntry(key: source, value: _) in look.content.entries) {
      for (final feature in _featuresOf(look, source)) {
        final geometry = feature['geometry']! as Map;
        final coordinates = geometry['coordinates'] as List;
        final properties = feature['properties']! as Map;
        switch (geometry['type']) {
          case 'Polygon':
            final area = Path()
              ..addPolygon([
                for (final pair in coordinates.single as List) at(pair),
              ], true);
            _stripes(canvas, area);
          case 'LineString':
            canvas.drawLine(
              at(coordinates.first),
              at(coordinates.last),
              Paint()
                ..color = colors.text
                ..strokeWidth = 3,
            );
          case 'Point':
            if (source == 'chosen') {
              canvas.drawCircle(
                at(coordinates),
                30,
                Paint()
                  ..color = colors.text
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 4,
              );
            }
            _sign(
              canvas,
              look.signs[properties['sign'] ?? source]!,
              at(coordinates),
            );
        }
      }
    }
  }

  void _roads(Canvas canvas, Size size) {
    void line(double a, double b, double c, double d, Color color, double w) =>
        canvas.drawLine(
          Offset(size.width * a, size.height * b),
          Offset(size.width * c, size.height * d),
          Paint()
            ..color = color
            ..strokeWidth = w,
        );
    line(0, .9, 1, .78, colors.water, 18);
    for (final (color, more) in [(colors.roadEdge, 2.0), (colors.road, 0.0)]) {
      line(0, .4, .8, 1, color, 4 + more);
      line(.28, 0, .64, 1, color, 4 + more);
    }
    for (final (color, more) in [
      (colors.mainRoadEdge, 2.0),
      (colors.mainRoad, 0.0),
    ]) {
      line(0, .74, 1, .2, color, 9 + more);
      line(0, .2, 1, .7, color, 9 + more);
    }
  }

  void _stripes(Canvas canvas, Path area) {
    final stripes = look.signs['stripes']!;
    final bounds = area.getBounds();
    canvas
      ..save()
      ..clipPath(area);
    for (var x = bounds.left; x < bounds.right; x += stripes.size.width) {
      for (var y = bounds.top; y < bounds.bottom; y += stripes.size.height) {
        canvas
          ..save()
          ..translate(x, y);
        stripes.paint(canvas);
        canvas.restore();
      }
    }
    canvas
      ..restore()
      ..drawPath(
        area,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  void _sign(Canvas canvas, MapSign sign, Offset at) {
    final corner = at - sign.size.center(Offset.zero);
    canvas
      ..save()
      ..translate(corner.dx, corner.dy);
    sign.paint(canvas);
    canvas.restore();
  }

  /// As MapLibre: 512 dots for the whole earth, and twice as many with each zoom.
  Offset _onScreen(List<Object?> pair, Size size) {
    final earth = 512 * pow(2, camera.zoom);
    Offset on(double longitude, double latitude) {
      final part = sin(latitude * pi / 180);
      return Offset(
        (longitude / 360 + .5) * earth,
        (.5 - log((1 + part) / (1 - part)) / (4 * pi)) * earth,
      );
    }

    return on(pair[0]! as double, pair[1]! as double) -
        on(camera.longitude, camera.latitude) +
        size.center(Offset.zero);
  }

  @override
  bool shouldRepaint(_Painter old) => true;
}

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_map/map_look.dart';

import '../../../core/position/map_point.dart';
import '../../position/domain/position_tools.dart';
import '../domain/map_place.dart';
import 'controllers/map_controller.dart';

/// What the pages with the map need from the app.
class MapTools {
  const MapTools({
    required this.controller,
    required this.draw,
    required this.headingAt,
    required this.position,
    required this.share,
    required this.open,
    required this.onMap,
    required this.onSavedMaps,
    required this.onEmergency,
    required this.onUnlock,
  });

  final MapController controller;
  final MapDrawer draw;

  /// Where the top of the screen points.
  final Stream<Heading> Function(MapPoint at) headingAt;

  /// Finds out where the phone is, when somebody asks for it.
  final PositionTools position;

  /// Opens the list of apps that can send a text. False when there is none.
  final Future<bool> Function(String text) share;

  /// Shows a page, and completes with what it returns.
  final Future<T?> Function<T>(Widget page) open;

  /// Goes to the map.
  final VoidCallback onMap;

  /// Null when this version has none.
  final VoidCallback? onSavedMaps;
  final ValueChanged<MapPlace> onEmergency;
  final VoidCallback onUnlock;
}

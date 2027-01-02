import 'package:rescue_device/device_reading.dart';

import '../../../core/position/position.dart';
import 'position_finder.dart';

/// What a page needs to let somebody say where they are.
class PositionTools {
  const PositionTools({
    required this.finder,
    required this.choosePin,
    required this.openSettings,
  });

  final PositionFinder finder;

  /// Shows a map that begins at the given position. Null when the person went
  /// back without a point.
  final Future<Position?> Function(Position? start) choosePin;
  final Future<bool> Function(SettingsPage page) openSettings;
}

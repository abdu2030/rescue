import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A picture that the style of a map names. Two that look the same are equal.
abstract class MapSign {
  const MapSign();

  Size get size;

  void paint(Canvas canvas);
}

/// Draws a [MapLook]. Tests have another one.
typedef MapDrawer = Widget Function(MapLook look, MapFollower follower);

/// From where somebody looks at a map.
class MapCamera {
  const MapCamera({
    required this.latitude,
    required this.longitude,
    required this.zoom,
    this.turn = 0,
  });

  factory MapCamera.fromJson(Map<Object?, Object?> json) => MapCamera(
    latitude: json['latitude']! as double,
    longitude: json['longitude']! as double,
    zoom: json['zoom']! as double,
    turn: json['turn']! as double,
  );

  final double latitude;
  final double longitude;

  /// With 1 more, everything is twice as large.
  final double zoom;

  /// The direction that is at the top, in degrees from north over east.
  final double turn;

  Map<String, Object> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'zoom': zoom,
    'turn': turn,
  };
}

/// How far somebody can move a map.
class MapLimits {
  const MapLimits({
    required this.north,
    required this.east,
    required this.south,
    required this.west,
    required this.minZoom,
    required this.maxZoom,
  });

  final double north;
  final double east;
  final double south;
  final double west;
  final double minZoom;
  final double maxZoom;

  Map<String, Object> toJson() => {
    'north': north,
    'east': east,
    'south': south,
    'west': west,
    'minZoom': minZoom,
    'maxZoom': maxZoom,
  };
}

/// Everything that a map shows.
class MapLook {
  const MapLook({
    required this.style,
    required this.signs,
    required this.pressable,
    required this.content,
    required this.start,
    required this.limits,
  });

  /// Where the letters of this package are, for a style.
  static const letters = 'asset://rescue_map/letters/{fontstack}/{range}.pbf';
  static const regular = 'NotoSans-Regular';
  static const medium = 'NotoSans-Medium';

  /// As JSON, in the style specification of MapLibre.
  final String style;

  /// The pictures that the style names.
  final Map<String, MapSign> signs;

  /// The layers with something to press.
  final List<String> pressable;

  /// The GeoJSON of each source that changes.
  final Map<String, String> content;

  /// Counts only at the beginning.
  final MapCamera start;

  /// Counts only at the beginning.
  final MapLimits limits;

  bool hasSameStyle(MapLook other) =>
      style == other.style && mapEquals(signs, other.signs);
}

/// What somebody pressed on a map.
class MapPress {
  const MapPress({
    required this.latitude,
    required this.longitude,
    this.id,
    this.isGroup = false,
  });

  final double latitude;
  final double longitude;

  /// Of the place, when there is one under the finger.
  final String? id;

  /// Several places that are too near to each other for this size.
  final bool isGroup;
}

/// Moves a map.
abstract interface class MapHand {
  Future<void> moveTo(MapCamera camera);
}

/// Hears what happens on a map.
class MapFollower {
  const MapFollower({
    required this.onReady,
    required this.onMoved,
    required this.onPressed,
    required this.onFailed,
  });

  final ValueChanged<MapHand> onReady;

  /// After each movement.
  final ValueChanged<MapCamera> onMoved;
  final ValueChanged<MapPress> onPressed;

  /// The file, or the phone, cannot draw it. The words are for developers.
  final ValueChanged<String> onFailed;
}

import 'package:flutter/foundation.dart';
import 'package:rescue_map/map_look.dart';

import '../../../../core/position/map_point.dart';
import '../../../../core/position/position.dart';
import '../../domain/known_places.dart';
import '../../domain/map_area.dart';
import '../../domain/map_place.dart';
import '../../domain/shown_map.dart';

/// A point that the map goes to. Each one counts once.
class MapFocus {
  MapFocus(this.point, {this.zoom});

  final MapPoint point;

  /// Null to keep the one before, when it is large enough.
  final double? zoom;
}

/// What the map shows, and what somebody chose on it. All of it is gone when the
/// app closes, also where the person is.
class MapController extends ChangeNotifier {
  MapController({
    required Future<List<ShownMap>> Function() readMaps,
    DateTime Function() clock = DateTime.now,
  }) : _readMaps = readMaps,
       _clock = clock;

  final Future<List<ShownMap>> Function() _readMaps;
  final DateTime Function() _clock;
  bool _isDisposed = false;

  DateTime get now => _clock();

  /// The saved maps are not known yet.
  bool get isLoading => _isLoading;
  bool _isLoading = true;

  /// By name.
  List<ShownMap> get maps => _maps;
  List<ShownMap> _maps = const [];
  List<Object>? _lastEditions;
  String? _areaId;

  /// The one that is on the screen. Null when none is saved.
  ShownMap? get map =>
      _maps.where((it) => it.areaId == _areaId).firstOrNull ??
      _maps.firstOrNull;

  /// From where somebody looked at each area the last time.
  final _cameras = <String, MapCamera>{};

  MapCamera? cameraOf(ShownMap map) => _cameras[map.areaId];

  void moved(ShownMap map, MapCamera camera) {
    _cameras[map.areaId] = camera;
    // It is there. Later the map must begin where the person left it.
    _focus = null;
  }

  KnownPlaces get known => _known;
  KnownPlaces _known = const KnownPlaces();

  /// Without those that ended.
  List<MapPlace> get places => [
    for (final place in _known.places)
      if (!place.hasEnded(now)) place,
  ];

  /// Null when it ended, or when this person may not see it any more.
  MapPlace? place(String id) => places.where((it) => it.id == id).firstOrNull;

  /// Where the person said that they are. It never leaves the phone by itself.
  Position? get here => _here;
  Position? _here;

  /// What somebody pressed: a place, or any other point.
  MapPlace? get chosenPlace => switch (_chosenId) {
    null => null,
    final id => place(id),
  };
  String? _chosenId;
  MapPoint? get chosenPoint => _chosenPoint;
  MapPoint? _chosenPoint;

  MapFocus? get focus => _focus;
  MapFocus? _focus;

  MapPlace? get nearest => switch (_here) {
    null => null,
    final here => nearestSafePlace(places, here.point, now: now),
  };

  /// A danger area around [point], or one that could be around it.
  MapPlace? dangerAt(MapPoint point, {int within = 0}) =>
      places.where((it) => it.covers(point, within: within)).firstOrNull;

  /// The nearest first, or by name as long as nobody knows where the person is.
  List<MapPlace> placesOf(bool Function(PlaceKind kind) isMeant) {
    final those = [
      for (final place in places)
        if (isMeant(place.kind)) place,
    ];
    final here = _here?.point;
    final away = {
      if (here != null)
        for (final place in those) place: here.distanceTo(place.point),
    };
    return those..sort((a, b) {
      final byWay = here == null ? 0 : away[a]!.compareTo(away[b]!);
      return byWay != 0 ? byWay : a.name.compareTo(b.name);
    });
  }

  void showPlaces(KnownPlaces known) {
    _known = known;
    _changed();
  }

  /// A download tells about each part of it. Only another map is news here.
  Future<void> mapsChanged(Iterable<MapArea> areas) async {
    final editions = [
      for (final area in areas)
        if (area.active case final active?) ...[
          area.id,
          active.version,
          active.sha256,
          area.withdrawnAt != null,
        ],
    ];
    if (listEquals(editions, _lastEditions)) return;
    _lastEditions = editions;
    await refresh();
  }

  Future<void> refresh() async {
    _maps = await _readMaps()
      ..sort((a, b) => a.edition.name.compareTo(b.edition.name));
    _isLoading = false;
    _changed();
  }

  void showArea(String areaId) {
    _areaId = areaId;
    _changed();
  }

  /// [here] is null when the person takes the mark away.
  void mark(Position? here) {
    _here = here;
    if (here != null) _goTo(here.point);
    _changed();
  }

  void choose(MapPlace place, {bool isOnScreen = false}) {
    _chosenId = place.id;
    _chosenPoint = null;
    if (!isOnScreen) _goTo(place.point);
    _changed();
  }

  void choosePoint(MapPoint point, {bool isOnScreen = false}) {
    _chosenId = null;
    _chosenPoint = point;
    if (!isOnScreen) _goTo(point);
    _changed();
  }

  void endChoice() {
    _chosenId = null;
    _chosenPoint = null;
    _changed();
  }

  /// Whether a saved map shows it.
  bool isOnMap(MapPoint point) => _maps.any((it) => it.frame.contains(point));

  void _goTo(MapPoint point) {
    if (!(map?.frame.contains(point) ?? false)) {
      final other = _maps.where((it) => it.frame.contains(point)).firstOrNull;
      if (other == null) return;
      _areaId = other.areaId;
    }
    _focus = MapFocus(point);
  }

  void _changed() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

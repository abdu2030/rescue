import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

final addisFrame = MapFrame(
  southWest: MapPoint(8.82, 38.62),
  northEast: MapPoint(9.12, 38.98),
  minZoom: 0,
  maxZoom: 15,
);

/// Maps without files, for tests that walk through the app.
class FakeMapStock implements MapStock {
  FakeMapStock([List<StoredMap> maps = const []]) : _maps = [...maps];

  List<StoredMap> _maps;

  @override
  Future<List<StoredMap>> load() async => [..._maps];

  /// The smallest map has the frame of a part of Addis Ababa. Its file is not on
  /// this computer.
  @override
  Future<List<ShownMap>> shown() async => [
    for (final map in _maps)
      if (map.state == MapState.active)
        ShownMap(
          edition: map.edition,
          path: '/maps/${map.areaId}-${map.edition.version}.pmtiles',
          frame: addisFrame,
          isWithdrawn: _find(map.areaId, MapState.withdrawn) != null,
        ),
  ];

  StoredMap? _find(String areaId, MapState state) =>
      _maps.where((it) => it.areaId == areaId && it.state == state).firstOrNull;

  void _put(StoredMap map) => _maps = [
    for (final it in _maps)
      if (it.areaId != map.areaId || it.state != map.state) it,
    map,
  ];

  void _change(
    StoredMap map, {
    MapState? state,
    MapWish? wish,
    int? loadedBytes,
  }) {
    _maps.remove(map);
    _put(
      StoredMap(
        edition: map.edition,
        state: state ?? map.state,
        since: map.since,
        wish: wish ?? map.wish,
        loadedBytes: loadedBytes ?? map.loadedBytes,
        isRetry: map.isRetry,
      ),
    );
  }

  @override
  Future<void> begin(
    MapEdition edition, {
    required MapWish wish,
    bool isRetry = false,
  }) async => _put(
    StoredMap(
      edition: edition,
      state: MapState.loading,
      since: DateTime.now(),
      wish: wish,
      isRetry: isRetry,
    ),
  );

  @override
  Future<void> want(String areaId, MapWish wish) async =>
      _change(_find(areaId, MapState.loading)!, wish: wish);

  @override
  Future<void> append(
    String areaId,
    Stream<List<int>> bytes, {
    required void Function(int loadedBytes) onLoaded,
  }) async {
    var length = _find(areaId, MapState.loading)!.loadedBytes;
    try {
      await for (final part in bytes) {
        onLoaded(length += part.length);
      }
    } finally {
      _change(_find(areaId, MapState.loading)!, loadedBytes: length);
    }
  }

  @override
  Future<bool> activate(String areaId) async {
    if (_find(areaId, MapState.active) case final active?) {
      _change(active, state: MapState.earlier);
    }
    _change(_find(areaId, MapState.loading)!, state: MapState.active);
    return true;
  }

  @override
  Future<void> refuse(String areaId) async =>
      _change(_find(areaId, MapState.loading)!, state: MapState.damaged);

  @override
  Future<bool> goBack(String areaId) async {
    final earlier = _find(areaId, MapState.earlier);
    if (earlier == null) return false;
    _change(_find(areaId, MapState.active)!, state: MapState.returned);
    _change(earlier, state: MapState.active);
    return true;
  }

  @override
  Future<void> withdraw(String areaId) async {
    final active = _find(areaId, MapState.active)!;
    _put(
      StoredMap(
        edition: active.edition,
        state: MapState.withdrawn,
        since: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> remove(String areaId, {MapState? only}) async =>
      _maps.removeWhere(
        (it) => it.areaId == areaId && (only == null || it.state == only),
      );
}

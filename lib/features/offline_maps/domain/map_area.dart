import 'map_edition.dart';
import 'map_stock.dart';

/// Why a map that somebody wants is not loading now.
enum MapHold {
  paused,
  internet,
  wifi,
  battery,
  room,

  /// The server did not answer, or the line broke. The phone tries again.
  server,

  /// Another map comes first.
  turn,
}

/// Everything about the map of one area: what is on this phone, and what the
/// server has.
class MapArea {
  const MapArea({
    required this.id,
    this.active,
    this.earlier,
    this.loading,
    this.hold,
    this.refused,
    this.update,
    this.withdrawnAt,
  });

  final String id;

  /// The map that the app shows.
  final MapEdition? active;

  /// The person can go back to it.
  final MapEdition? earlier;
  final StoredMap? loading;

  /// Null while it is loading or checked.
  final MapHold? hold;

  /// A newer one that this phone does not load again by itself.
  final StoredMap? refused;

  /// What a person can load: the first one of this area, or a newer one. Null
  /// while it is loading.
  final MapEdition? update;

  /// When this phone learned that the server took the map back. It may be wrong.
  final DateTime? withdrawnAt;

  MapEdition get _newest => update ?? loading?.edition ?? active!;
  String get name => _newest.name;

  bool get isOnPhone => active != null || loading != null;

  /// All of it is there, and is compared with what the server described.
  bool get isChecking =>
      hold == null &&
      loading != null &&
      loading!.loadedBytes == loading!.edition.bytes;

  MapArea withLoaded(int bytes) => MapArea(
    id: id,
    active: active,
    earlier: earlier,
    loading: switch (loading) {
      null => null,
      final it => StoredMap(
        edition: it.edition,
        state: it.state,
        since: it.since,
        wish: it.wish,
        isRetry: it.isRetry,
        loadedBytes: bytes,
      ),
    },
    hold: hold,
    refused: refused,
    update: update,
    withdrawnAt: withdrawnAt,
  );
}

/// By name, so that an area keeps its place.
List<MapArea> areasOf(
  List<StoredMap> stored,
  List<MapEdition> offers, {
  required DateTime now,
  Map<String, MapHold?> holds = const {},
}) {
  final ids = {
    for (final map in stored) map.areaId,
    for (final offer in offers) offer.areaId,
  };
  final areas = <MapArea>[];
  for (final id in ids) {
    StoredMap? inState(MapState state) =>
        stored.where((it) => it.areaId == id && it.state == state).firstOrNull;
    final active = inState(MapState.active)?.edition;
    final loading = inState(MapState.loading);
    final offer = offers
        .where((it) => it.areaId == id && !it.hasEnded(now))
        .firstOrNull;
    final isNews =
        loading == null &&
        offer != null &&
        (active == null || offer.version > active.version);
    // What was refused is over as soon as nobody offers it any more.
    if (!isNews && active == null && loading == null) continue;
    final refused = inState(MapState.damaged) ?? inState(MapState.returned);
    areas.add(
      MapArea(
        id: id,
        active: active,
        earlier: inState(MapState.earlier)?.edition,
        loading: loading,
        hold: holds[id],
        refused: isNews && refused?.edition.version == offer.version
            ? refused
            : null,
        update: isNews ? offer : null,
        withdrawnAt: inState(MapState.withdrawn)?.since,
      ),
    );
  }
  return areas..sort((a, b) {
    final order = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return order != 0 ? order : a.id.compareTo(b.id);
  });
}

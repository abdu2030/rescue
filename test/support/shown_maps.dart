import 'package:material_ui/material_ui.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';

/// Shows maps in any state on the page, and notes what a person wants.
class ShownMaps implements MapDownloads {
  ShownMaps({this.areas = const [], DateTime? now})
    : now = now ?? DateTime(2026, 8, 5, 12);

  final DateTime now;
  late final controller = MapsController(this, clock: () => now);

  @override
  List<MapArea> areas;

  @override
  bool knowsOffers = true;

  @override
  bool isLoading = false;

  @override
  bool hasFailed = false;

  @override
  DateTime? nextTryAt;

  /// What [wouldCostMoney] answers.
  bool isMetered = false;
  final wanted = <String>[];

  Widget screen() => SavedMapsScreen(controller: controller);

  @override
  Future<bool> get wouldCostMoney async => isMetered;

  @override
  void offersChanged() => wanted.add('look');

  @override
  Future<void> load(String areaId, {required bool alsoMobile}) async =>
      wanted.add('load $areaId${alsoMobile ? ' also mobile' : ''}');

  @override
  Future<void> pause(String areaId) async => wanted.add('pause $areaId');

  @override
  Future<void> stop(String areaId) async => wanted.add('stop $areaId');

  @override
  Future<void> remove(String areaId) async => wanted.add('remove $areaId');

  @override
  Future<void> goBack(String areaId) async => wanted.add('goBack $areaId');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const mapMegabyte = 1024 * 1024;

MapEdition shownEdition({
  String areaId = 'addis',
  String name = 'Addis Ababa',
  int version = 3,
  int megabytes = 48,
  DateTime? madeOn,
  DateTime? endsOn,
}) => MapEdition(
  areaId: areaId,
  name: name,
  version: version,
  madeOn: madeOn ?? DateTime.utc(2026, 7, 24),
  endsOn: endsOn ?? DateTime.utc(2027, 1, 24),
  bytes: megabytes * mapMegabyte,
  sha256: '0' * 64,
  path: 'maps/$areaId-$version.pmtiles',
);

StoredMap shownLoading(
  MapEdition edition, {
  double megabytes = 12.5,
  bool isRetry = false,
}) => StoredMap(
  edition: edition,
  state: MapState.loading,
  since: DateTime.utc(2026, 8, 5),
  loadedBytes: (megabytes * mapMegabyte).round(),
  isRetry: isRetry,
);

StoredMap shownRefusal(MapEdition edition, MapState state) =>
    StoredMap(edition: edition, state: state, since: DateTime.utc(2026, 8, 5));

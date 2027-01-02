import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue_device/device_reading.dart';

import 'drawn_map.dart';
import 'fake_map_stock.dart';
import 'fake_positions.dart';
import 'shown_maps.dart';

/// A shelter that is open, unless the test says something else.
MapPlace testPlace({
  String id = 'place_shelter',
  PlaceKind kind = PlaceKind.shelter,
  String name = 'Meskel Square shelter',
  MapPoint? point,
  required DateTime confirmedAt,
  String source = 'Bole sub-city',
  String? note,
  ShelterState? shelter,
  int? freePlaces,
  int? radiusMeters,
  DateTime? endsAt,
}) => MapPlace(
  id: id,
  kind: kind,
  name: name,
  point: point ?? MapPoint(9.0105, 38.7613),
  source: source,
  confirmedAt: confirmedAt,
  note: note,
  shelter: shelter ?? (kind == PlaceKind.shelter ? ShelterState.open : null),
  freePlaces: freePlaces,
  radiusMeters: radiusMeters,
  endsAt: endsAt,
);

/// The map pages with a pretended app around them, at noon.
class MapOnScreen {
  MapOnScreen({
    List<MapPlace> places = const [],
    List<ShownMap>? maps,
    this.canReceive = true,
    this.isLocked = false,
    this.hasSavedMaps = true,
  }) : maps = maps ?? [shownMap()] {
    show(places);
  }

  static final noon = DateTime(2026, 8, 5, 12);

  DateTime now = noon;
  final bool canReceive;
  final bool isLocked;
  final bool hasSavedMaps;
  List<ShownMap> maps;
  Stream<Heading> headings = const Stream.empty();

  /// What the app was asked to do.
  final asked = <String>[];
  final shared = <String>[];
  final opened = <SettingsPage>[];

  /// Where the phone is.
  final reader = FakePositionReader();

  late final controller = MapController(
    readMaps: () async => [...maps],
    clock: () => now,
  );

  void show(List<MapPlace> places) => controller.showPlaces(
    KnownPlaces(
      places: places,
      canReceive: canReceive,
      checkedAt: canReceive ? noon.subtract(const Duration(hours: 1)) : null,
      isLocked: isLocked,
    ),
  );

  static ShownMap shownMap({
    String areaId = 'addis',
    String name = 'Addis Ababa',
    DateTime? madeOn,
    DateTime? endsOn,
    bool isWithdrawn = false,
    MapFrame? frame,
  }) => ShownMap(
    edition: shownEdition(
      areaId: areaId,
      name: name,
      madeOn: madeOn ?? DateTime.utc(2026, 8, 2),
      endsOn: endsOn,
    ),
    path: '/maps/$areaId.pmtiles',
    frame: frame ?? addisFrame,
    isWithdrawn: isWithdrawn,
  );

  static String placeText(MapPlace place) => place.id;

  /// [page] is the map when it is null.
  Widget screen([Widget Function(MapTools tools)? page]) => _App(this, page);

  MapTools _toolsIn(BuildContext context) => MapTools(
    controller: controller,
    draw: DrawnMap.new,
    headingAt: (_) => headings,
    position: positionTools(reader, opened: opened, clock: () => now),
    share: (text) async {
      shared.add(text);
      return true;
    },
    open: <T>(page) =>
        Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page)),
    onMap: () => asked.add('map'),
    onSavedMaps: hasSavedMaps ? () => asked.add('saved maps') : null,
    onEmergency: (place) => asked.add('emergency ${place.name}'),
    onUnlock: () => asked.add('unlock'),
  );
}

class _App extends StatefulWidget {
  const _App(this.app, this.page);

  final MapOnScreen app;
  final Widget Function(MapTools tools)? page;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  @override
  void initState() {
    super.initState();
    widget.app.controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final tools = widget.app._toolsIn(context);
    return widget.page?.call(tools) ??
        Scaffold(
          body: SafeArea(child: MapScreen(tools: tools)),
        );
  }
}

/// The map on the screen.
DrawnMapState drawnMap(WidgetTester tester) =>
    tester.state(find.byType(DrawnMap));

final addisMiddle = addisFrame.middle;

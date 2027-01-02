import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/app/theme/rescue_theme.dart';
import 'package:rescue/core/position/map_point.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/design_system/tokens/map_colors.dart';
import 'package:rescue/features/offline_maps/offline_maps.dart';
import 'package:rescue/features/offline_maps/presentation/drawing/map_content.dart';
import 'package:rescue/features/offline_maps/presentation/drawing/map_signs.dart';
import 'package:rescue/features/offline_maps/presentation/drawing/map_style.dart';
import 'package:rescue_map/map_look.dart';

import '../../support/map_on_screen.dart';

/// Nobody sees a mistake in the words for MapLibre before the map stays empty on
/// a phone. So these tests look at every word that has to fit to another one.
void main() {
  final now = DateTime.utc(2026, 8, 5, 12);

  Map<String, Object?> styleOf({
    MapColors colors = MapColors.day,
    double textScale = 1,
    bool isEthiopicFirst = false,
  }) =>
      jsonDecode(
            mapStyleOf(
              MapOnScreen.shownMap(),
              colors: colors,
              textScale: textScale,
              isEthiopicFirst: isEthiopicFirst,
            ),
          )
          as Map<String, Object?>;

  List<Map<String, Object?>> layersOf(Map<String, Object?> style) =>
      (style['layers']! as List).cast();

  /// Every text anywhere in [json].
  Iterable<String> textsIn(Object? json) sync* {
    switch (json) {
      case final String text:
        yield text;
      case final List<Object?> list:
        yield* list.expand(textsIn);
      case final Map<String, Object?> map:
        yield* map.values.expand(textsIn);
    }
  }

  test('no part of a map comes from the internet', () {
    final style = styleOf();
    final addresses = textsIn(style).where((it) => it.contains('://')).toList();
    expect(addresses, [
      'asset://rescue_map/letters/{fontstack}/{range}.pbf',
      'pmtiles://file:///maps/addis.pmtiles',
    ]);
  });

  test('each layer has its own name and a source that is there', () {
    final style = styleOf();
    final sources = (style['sources']! as Map).keys.toSet();
    final layers = layersOf(style);
    final names = [for (final layer in layers) layer['id']! as String];
    expect(names.toSet(), hasLength(names.length));
    for (final layer in layers.skip(1)) {
      expect(sources, contains(layer['source']), reason: '${layer['id']}');
    }
    expect(names, containsAll(MapSources.pressable));
    // The topmost is first for a finger, and last for the painter.
    expect([
      for (final name in names)
        if (MapSources.pressable.contains(name)) name,
    ], isNotEmpty);
    final order = [
      for (final name in MapSources.pressable) names.indexOf(name),
    ];
    expect(
      order.first,
      greaterThan(order.skip(1).reduce((a, b) => a > b ? a : b)),
    );
  });

  test('the style asks only for parts that the map files have', () {
    const parts = {
      'boundaries',
      'buildings',
      'earth',
      'landcover',
      'landuse',
      'places',
      'pois',
      'roads',
      'water',
    };
    for (final layer in layersOf(styleOf())) {
      if (layer['source'] != 'map') continue;
      expect(parts, contains(layer['source-layer']), reason: '${layer['id']}');
    }
  });

  test('the letters of the style are in the app, also for Amharic', () {
    final fonts = {
      for (final layer in layersOf(styleOf()))
        if (layer['layout'] case {'text-font': final List<Object?> names})
          ...names.cast<String>(),
    };
    expect(fonts, {MapLook.regular, MapLook.medium});
    final folder = MapLook.letters
        .replaceFirst(
          'asset://',
          'packages/rescue_map/android/src/main/assets/',
        )
        .replaceFirst('{range}', '0-255');
    for (final font in fonts) {
      final latin = File(folder.replaceFirst('{fontstack}', font));
      expect(latin.lengthSync(), greaterThan(10000), reason: font);
      final ethiopic = File(latin.path.replaceFirst('0-255', '4608-4863'));
      expect(ethiopic.lengthSync(), greaterThan(10000), reason: font);
    }
  });

  test('every sign that something names is there', () {
    final signs = mapSignsOf(RescueTheme.light().colorScheme);
    final named = <String>{
      for (final layer in layersOf(styleOf())) ...[
        if (layer['paint'] case {'fill-pattern': final String name}) name,
        if (layer['layout'] case {'icon-image': final Object image})
          ...switch (image) {
            final String name => [name],
            // Every second word of a "match" is a sign, and its last one.
            ['match', _, ...final List<Object?> rest] => [
              for (var i = 1; i < rest.length; i += 2) rest[i]! as String,
              rest.last! as String,
            ],
            _ => const <String>[],
          },
      ],
    };
    expect(named, containsAll(['stripes', 'here', 'map-police']));
    for (final kind in PlaceKind.values) {
      for (final age in const [Duration(hours: 1), Duration(hours: 9)]) {
        for (final shelter in [
          null,
          if (kind == PlaceKind.shelter) ...ShelterState.values,
        ]) {
          for (final type in [
            null,
            if (kind == PlaceKind.emergency)
              for (final type in IncidentType.values) type.name,
          ]) {
            final content = mapContentOf(
              places: [
                MapPlace(
                  id: 'place_a',
                  kind: kind,
                  name: 'A',
                  point: MapPoint(9, 38),
                  source: 'B',
                  confirmedAt: now.subtract(age),
                  shelter: shelter,
                  incidentType: type,
                ),
              ],
              now: now,
              nameOf: (place) => place.name,
              chosenPoint: MapPoint(9, 38),
            );
            named.addAll([
              for (final text in content.values)
                for (final feature
                    in (jsonDecode(text) as Map)['features'] as List)
                  if (((feature as Map)['properties'] as Map)['sign']
                      case final String sign)
                    sign,
            ]);
          }
        }
      }
    }
    expect(signs.keys, unorderedEquals(named));
  });

  test('names are in letters that the app has', () {
    // As MapLibre: the few words that the style uses for a name.
    Object? read(Object? words, Map<String, String> names) => switch (words) {
      ['get', final String key] => names[key],
      ['coalesce', ...final List<Object?> all] =>
        all.map((it) => read(it, names)).nonNulls.firstOrNull,
      ['==', final a, final b] => read(a, names) == read(b, names),
      ['case', final a, final b, final c, final d, final e] =>
        read(a, names)! as bool
            ? read(b, names)
            : read(c, names)! as bool
            ? read(d, names)
            : read(e, names),
      ['match', final what, final List<Object?> those, final a, final b] =>
        read(those.contains(read(what, names)) ? a : b, names),
      _ => words,
    };
    String? nameOf(Map<String, String> names, {bool isAmharic = false}) {
      final towns = layersOf(
        styleOf(isEthiopicFirst: isAmharic),
      ).firstWhere((it) => it['id'] == 'towns');
      return read((towns['layout']! as Map)['text-field'], names) as String?;
    }

    const addis = {
      'name': 'አዲስ አበባ',
      'script': 'Ethiopic',
      'name:en': 'Addis Ababa',
    };
    expect(nameOf(addis), 'Addis Ababa');
    expect(nameOf(addis, isAmharic: true), 'አዲስ አበባ');
    expect(nameOf({...addis}..remove('name:en')), 'አዲስ አበባ');
    expect(nameOf({'name': 'Bole'}), 'Bole');
    expect(nameOf({'name': 'Bole'}, isAmharic: true), 'Bole');
    expect(
      nameOf({
        'name': 'Bole',
        'name2': 'ቦሌ',
        'script2': 'Ethiopic',
      }, isAmharic: true),
      'ቦሌ',
    );
    // The app has no letters for these, so there is no name.
    expect(nameOf({'name': 'Ελλάδα', 'script': 'Greek'}), '');
    expect(
      nameOf({'name': '中国', 'script': 'Han', 'name:en': 'China'}),
      'China',
    );
  });

  test('names grow with the letters of the phone, and not without end', () {
    num sizeOf(double textScale) {
      final towns = layersOf(
        styleOf(textScale: textScale),
      ).firstWhere((it) => it['id'] == 'towns');
      return (towns['layout']! as Map)['text-size'] as num;
    }

    expect(sizeOf(1.5), sizeOf(1) * 1.5);
    expect(sizeOf(3), sizeOf(1) * 1.6);
  });

  test('names can be read on every ground of the map', () {
    double contrast(Color a, Color b) {
      final (light, dark) = (a.computeLuminance(), b.computeLuminance());
      return (light > dark ? light + .05 : dark + .05) /
          (light > dark ? dark + .05 : light + .05);
    }

    for (final colors in [MapColors.day, MapColors.night]) {
      for (final ground in [
        colors.land,
        colors.green,
        colors.water,
        colors.building,
        colors.road,
        colors.mainRoad,
        colors.textEdge,
      ]) {
        expect(contrast(colors.text, ground), greaterThan(4.5));
      }
      expect(contrast(colors.waterText, colors.water), greaterThan(4.5));
    }
  });

  group('what is on the map', () {
    final shelter = testPlace(confirmedAt: now);
    final flood = testPlace(
      id: 'place_flood',
      kind: PlaceKind.hazard,
      name: 'Flood water',
      point: MapPoint(9, 38.8),
      confirmedAt: now,
      radiusMeters: 300,
    );

    Map<String, List<Object?>> content({
      MapPoint? here,
      MapPlace? chosenPlace,
      MapPoint? chosenPoint,
    }) => {
      for (final MapEntry(key: source, value: text) in mapContentOf(
        places: [shelter, flood],
        now: now,
        nameOf: (place) => 'The ${place.name}',
        here: here,
        chosenPlace: chosenPlace,
        chosenPoint: chosenPoint,
      ).entries)
        source: (jsonDecode(text) as Map)['features'] as List,
    };

    test('has a source for everything that the style draws', () {
      expect(content().keys, unorderedEquals(MapSources.all));
      expect(
        (styleOf()['sources']! as Map).keys,
        unorderedEquals([...MapSources.all, 'map']),
      );
    });

    test('a place is at its longitude and latitude, with its name', () {
      expect(content()['safe'], [
        {
          'type': 'Feature',
          'properties': {
            'id': 'place_shelter',
            'sign': 'shelter',
            'name': 'The Meskel Square shelter',
          },
          'geometry': {
            'type': 'Point',
            'coordinates': [38.7613, 9.0105],
          },
        },
      ]);
    });

    test('a danger is never in a group, and its area is as large as it is', () {
      expect(MapSources.grouped, isNot(contains(MapSources.dangers)));
      expect(content()['dangers'], hasLength(1));
      final area = content()['areas']!.single! as Map;
      final ring =
          ((area['geometry'] as Map)['coordinates'] as List).single as List;
      expect(ring.first, ring.last);
      for (final pair in ring.cast<List<Object?>>()) {
        final corner = MapPoint(pair[1]! as double, pair[0]! as double);
        expect(flood.point.distanceTo(corner), closeTo(300, 1));
      }
    });

    test('a line goes from the person to what they chose', () {
      final here = MapPoint(9.02, 38.75);
      expect(content()['way'], isEmpty);
      expect(content(here: here)['way'], isEmpty);
      expect(content(chosenPlace: shelter)['way'], isEmpty);
      for (final found in [
        content(here: here, chosenPlace: shelter),
        content(here: here, chosenPoint: shelter.point),
      ]) {
        final line = found['way']!.single! as Map;
        expect((line['geometry'] as Map)['coordinates'], [
          [38.75, 9.02],
          [38.7613, 9.0105],
        ]);
        expect(found['here'], hasLength(1));
        expect(found['chosen'], hasLength(1));
      }
    });
  });
}

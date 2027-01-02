import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:rescue_map/map_look.dart';

import '../../../../design_system/tokens/map_colors.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../domain/shown_map.dart';

/// What changes on a map, each a source of its own.
abstract final class MapSources {
  static const areas = 'areas';
  static const way = 'way';
  static const safe = 'safe';
  static const emergencies = 'emergencies';
  static const dangers = 'dangers';
  static const here = 'here';
  static const chosen = 'chosen';

  /// Nearer than this on the screen, signs become one with their number. Dangers
  /// never do, because nobody may miss one.
  static const grouped = {safe, emergencies};
  static const all = {areas, way, safe, emergencies, dangers, here, chosen};

  /// The layers with something to press, the topmost first.
  static const pressable = [
    chosen,
    dangers,
    emergencies,
    '$emergencies-groups',
    safe,
    '$safe-groups',
  ];
}

const _nothing = {'type': 'FeatureCollection', 'features': <Object>[]};
typedef _Json = Map<String, Object>;
typedef _Expression = List<Object>;

/// How MapLibre draws [map], in the kinds of things that Protomaps writes. See
/// `docs/protocol/map-packages-v1.md`.
String mapStyleOf(
  ShownMap map, {
  required MapColors colors,
  required double textScale,

  /// Names in Amharic before those in English.
  required bool isEthiopicFirst,
}) {
  final text = _Words(
    colors,
    // The map has to stay visible between its names.
    scale: min(textScale, 1.6),
    name: isEthiopicFirst ? _ethiopicName : _latinName,
  );
  return jsonEncode({
    'version': 8,
    'glyphs': MapLook.letters,
    'sources': {
      'map': {
        'type': 'vector',
        // Only this file. There is no address from which more could come.
        'url': 'pmtiles://${Uri.file(map.path, windows: false)}',
      },
      for (final name in MapSources.all)
        name: {
          'type': 'geojson',
          'data': _nothing,
          if (MapSources.grouped.contains(name)) ...{
            'cluster': true,
            'clusterRadius': 44,
            'clusterMaxZoom': 15,
          },
        },
    },
    'layers': [
      ..._ground(colors),
      ..._roads(colors),
      _area('border', 'boundaries', 'line', {
        'line-color': _hex(colors.border),
        'line-width': 1.2,
        'line-dasharray': [4, 2],
      }),
      ..._dangerAreas(),
      ...text.layers(),
      ..._signs(colors, text),
    ],
  });
}

List<_Json> _ground(MapColors colors) => [
  {
    'id': 'outside',
    'type': 'background',
    'paint': {'background-color': _hex(colors.outside)},
  },
  _area('land', 'earth', 'fill', {'fill-color': _hex(colors.land)}),
  _area('green', 'landuse', 'fill', {
    'fill-color': _hex(colors.green),
  }, filter: _kindIs(_greenKinds)),
  _area(
    'water',
    'water',
    'fill',
    {'fill-color': _hex(colors.water)},
    filter: [
      '==',
      ['geometry-type'],
      'Polygon',
    ],
  ),
  _area('river', 'water', 'line', {
    'line-color': _hex(colors.water),
    'line-width': _growing({10: 1, 15: 4, 18: 12}),
  }, filter: _kindIs(const ['river', 'stream', 'canal'])),
  _area('building', 'buildings', 'fill', {
    'fill-color': _hex(colors.building),
  }, from: 14),
];

const _greenKinds = [
  'park',
  'wood',
  'forest',
  'grass',
  'grassland',
  'meadow',
  'scrub',
  'nature_reserve',
  'garden',
  'golf_course',
  'pitch',
  'cemetery',
  'farmland',
];

/// The small ones below the large ones, and all edges below all roads.
List<_Json> _roads(MapColors colors) {
  final kinds = <(String, double, Color, Color, Map<double, double>)>[
    ('minor_road', 12, colors.road, colors.roadEdge, {12: .6, 15: 4, 18: 18}),
    (
      'major_road',
      7,
      colors.mainRoad,
      colors.mainRoadEdge,
      {8: .8, 12: 2.4, 15: 7, 18: 26},
    ),
    (
      'highway',
      5,
      colors.mainRoad,
      colors.mainRoadEdge,
      {6: 1, 12: 3.4, 15: 9, 18: 32},
    ),
  ];
  const round = {'line-cap': 'round', 'line-join': 'round'};
  return [
    _area(
      'path',
      'roads',
      'line',
      {
        'line-color': _hex(colors.path),
        'line-width': _growing({14: 1, 18: 3}),
        'line-dasharray': [2, 1.5],
      },
      filter: _kindIs(const ['path']),
      from: 14,
    ),
    for (final (kind, from, _, edge, width) in kinds)
      _area(
        '$kind-edge',
        'roads',
        'line',
        {
          'line-color': _hex(edge),
          'line-width': _growing({
            for (final MapEntry(key: zoom, value: size) in width.entries)
              zoom: size + 1.6,
          }),
        },
        filter: _kindIs([kind]),
        from: max(from, 11),
        layout: round,
      ),
    for (final (kind, from, color, _, width) in kinds)
      _area(
        kind,
        'roads',
        'line',
        {'line-color': _hex(color), 'line-width': _growing(width)},
        filter: _kindIs([kind]),
        from: from,
        layout: round,
      ),
    _area('rail', 'roads', 'line', {
      'line-color': _hex(colors.path),
      'line-width': _growing({10: .8, 18: 3}),
      'line-dasharray': [5, 2],
    }, filter: _kindIs(const ['rail'])),
  ];
}

/// Stripes and a thick edge, so that nobody needs to see the colour.
List<_Json> _dangerAreas() => [
  {
    'id': 'danger-stripes',
    'type': 'fill',
    'source': MapSources.areas,
    'paint': {'fill-pattern': 'stripes'},
  },
  {
    'id': 'danger-edge',
    'type': 'line',
    'source': MapSources.areas,
    'paint': {'line-color': _hex(RescueColors.ink), 'line-width': 2},
  },
];

List<_Json> _signs(MapColors colors, _Words text) => [
  {
    'id': 'way',
    'type': 'line',
    'source': MapSources.way,
    'layout': {'line-cap': 'round'},
    'paint': {
      'line-color': _hex(colors.text),
      'line-width': 3,
      'line-dasharray': [.5, 2],
    },
  },
  for (final name in MapSources.grouped) ...[
    text.signs(
      name,
      filter: [
        '!',
        ['has', 'point_count'],
      ],
    ),
    {
      'id': '$name-groups',
      'type': 'symbol',
      'source': name,
      'filter': ['has', 'point_count'],
      'layout': {
        'icon-image': '$name-group',
        'icon-allow-overlap': true,
        'text-field': ['get', 'point_count_abbreviated'],
        'text-font': [MapLook.medium],
        'text-size': 17,
        'text-allow-overlap': true,
      },
      'paint': {'text-color': _hex(RescueColors.paper)},
    },
  ],
  text.signs(MapSources.dangers),
  {
    'id': 'here',
    'type': 'symbol',
    'source': MapSources.here,
    'layout': {'icon-image': 'here', 'icon-allow-overlap': true},
  },
  {
    'id': 'chosen-ring',
    'type': 'circle',
    'source': MapSources.chosen,
    'paint': {
      'circle-radius': 30,
      'circle-opacity': 0,
      'circle-stroke-color': _hex(colors.text),
      'circle-stroke-width': 4,
    },
  },
  text.signs(MapSources.chosen),
];

/// Names and the signs that stand with them.
class _Words {
  const _Words(this.colors, {required this.scale, required this.name});

  final MapColors colors;
  final double scale;
  final _Expression name;

  Object _size(double size) => size * scale;

  _Json get _ink => {
    'text-color': _hex(colors.text),
    'text-halo-color': _hex(colors.textEdge),
    'text-halo-width': 1.4,
  };

  List<_Json> layers() => [
    _area(
      'road-names',
      'roads',
      'symbol',
      _ink,
      layout: {
        'symbol-placement': 'line',
        'text-field': name,
        'text-font': const [MapLook.regular],
        'text-size': _size(12),
      },
      filter: _kindIs(const ['highway', 'major_road', 'minor_road']),
      from: 13,
    ),
    _area(
      'water-names',
      'water',
      'symbol',
      {..._ink, 'text-color': _hex(colors.waterText)},
      layout: _layout(13),
      filter: [
        '==',
        ['geometry-type'],
        'Point',
      ],
    ),
    // What people name when they say where they are.
    _area(
      'landmarks',
      'pois',
      'symbol',
      _ink,
      layout: _layout(12),
      filter: _kindIs(const [
        'place_of_worship',
        'school',
        'university',
        'marketplace',
        'bus_station',
        'train_station',
        'stadium',
        'park',
        'attraction',
        'embassy',
        'townhall',
      ]),
      from: 15,
    ),
    // From the map, so nobody confirmed that they are open. They look quieter
    // than the signs of the app.
    _area(
      'help',
      'pois',
      'symbol',
      _ink,
      layout: {
        ..._layout(12),
        'icon-image': [
          'match',
          ['get', 'kind'],
          'police',
          'map-police',
          'pharmacy',
          'map-pharmacy',
          'map-hospital',
        ],
        'text-anchor': 'top',
        'text-offset': const [0, .9],
        'text-optional': true,
      },
      filter: _kindIs(const ['hospital', 'clinic', 'police', 'pharmacy']),
      from: 13,
    ),
    _area(
      'quarters',
      'places',
      'symbol',
      _ink,
      layout: _layout(14),
      filter: _kindIs(const ['neighbourhood', 'macrohood']),
      from: 11,
    ),
    _area(
      'towns',
      'places',
      'symbol',
      _ink,
      layout: {
        ..._layout(17),
        'text-font': const [MapLook.medium],
      },
      filter: _kindIs(const ['locality']),
      until: 15,
    ),
  ];

  _Json _layout(double size) => {
    'text-field': name,
    'text-font': const [MapLook.regular],
    'text-size': _size(size),
    'text-max-width': 8,
  };

  /// The signs of the app are always there. Only their names can be missing.
  _Json signs(String source, {_Expression? filter}) => {
    'id': source,
    'type': 'symbol',
    'source': source,
    'filter': ?filter,
    'layout': {
      'icon-image': ['get', 'sign'],
      'icon-allow-overlap': true,
      'text-field': [
        'step',
        ['zoom'],
        '',
        12,
        ['get', 'name'],
      ],
      'text-font': const [MapLook.medium],
      'text-size': _size(14),
      'text-anchor': 'top',
      'text-offset': const [0, 1.7],
      'text-max-width': 9,
      'text-optional': true,
    },
    'paint': _ink,
  };
}

/// English names first. Without one, only letters that the app has: others would
/// be empty places. `script` is missing for Latin letters.
const _Expression _latinName = [
  'coalesce',
  ['get', 'name:en'],
  [
    'match',
    [
      'coalesce',
      ['get', 'script'],
      '',
    ],
    ['', 'Ethiopic'],
    ['get', 'name'],
    '',
  ],
];

const _Expression _ethiopicName = [
  'case',
  [
    '==',
    ['get', 'script'],
    'Ethiopic',
  ],
  ['get', 'name'],
  [
    '==',
    ['get', 'script2'],
    'Ethiopic',
  ],
  ['get', 'name2'],
  _latinName,
];

_Json _area(
  String id,
  String part,
  String type,
  _Json paint, {
  _Json? layout,
  _Expression? filter,
  double? from,
  double? until,
}) => {
  'id': id,
  'type': type,
  'source': 'map',
  'source-layer': part,
  'paint': paint,
  'layout': ?layout,
  'filter': ?filter,
  'minzoom': ?from,
  'maxzoom': ?until,
};

_Expression _kindIs(List<String> kinds) => [
  'in',
  ['get', 'kind'],
  ['literal', kinds],
];

/// By the zoom. Twice as large with each step, as the map itself.
_Expression _growing(Map<double, double> sizes) => [
  'interpolate',
  ['exponential', 1.6],
  ['zoom'],
  for (final MapEntry(key: zoom, value: size) in sizes.entries) ...[zoom, size],
];

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

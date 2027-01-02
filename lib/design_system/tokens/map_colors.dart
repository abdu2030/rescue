import 'package:material_ui/material_ui.dart';

/// The ground of a map. It is pale, in the colours that people know from other
/// maps, because only the signs on it may stand out.
class MapColors {
  const MapColors._({
    required this.outside,
    required this.land,
    required this.green,
    required this.water,
    required this.building,
    required this.road,
    required this.roadEdge,
    required this.mainRoad,
    required this.mainRoadEdge,
    required this.path,
    required this.border,
    required this.text,
    required this.waterText,
    required this.textEdge,
  });

  static const day = MapColors._(
    outside: Color(0xFFDADDD8),
    land: Color(0xFFF4F2EC),
    green: Color(0xFFD3E5C8),
    water: Color(0xFFABCDE4),
    building: Color(0xFFE0DCD2),
    road: Color(0xFFFFFFFF),
    roadEdge: Color(0xFFBDBAB0),
    mainRoad: Color(0xFFFBE7B0),
    mainRoadEdge: Color(0xFFC0A15A),
    path: Color(0xFF9A8F7E),
    border: Color(0xFF8A7FA0),
    text: Color(0xFF2B3136),
    waterText: Color(0xFF174A72),
    textEdge: Color(0xFFFFFFFF),
  );

  static const night = MapColors._(
    outside: Color(0xFF0B0E10),
    land: Color(0xFF14191D),
    green: Color(0xFF192A1F),
    water: Color(0xFF17364E),
    building: Color(0xFF20282E),
    road: Color(0xFF3B464E),
    roadEdge: Color(0xFF0B0E10),
    mainRoad: Color(0xFF625E46),
    mainRoadEdge: Color(0xFF0B0E10),
    path: Color(0xFF66716F),
    border: Color(0xFF7D7594),
    text: Color(0xFFD9DFE1),
    waterText: Color(0xFFB9D6EC),
    textEdge: Color(0xFF0B0E10),
  );

  static MapColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;

  /// Where the saved map ends.
  final Color outside;
  final Color land;
  final Color green;
  final Color water;
  final Color building;
  final Color road;
  final Color roadEdge;
  final Color mainRoad;
  final Color mainRoadEdge;
  final Color path;
  final Color border;
  final Color text;
  final Color waterText;
  final Color textEdge;
}

import 'package:material_ui/material_ui.dart';
import 'package:rescue_map/map_look.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/map_place.dart';
import '../place_texts.dart';
import 'map_style.dart';

/// Every sign that [mapStyleOf] and [signNameOf] name. They are the ones of the
/// lists, so that people find a row of the list on the map.
Map<String, MapSign> mapSignsOf(ColorScheme colors) {
  PlaceSign sign(IconData icon, RescueTone tone, {bool isDoubtful = false}) =>
      PlaceSign(
        icon,
        ground: tone.ground(colors),
        ink: tone.onGround(colors),
        edge: colors.surface,
        isDoubtful: isDoubtful,
      );
  return {
    for (final kind in PlaceKind.values)
      if (kind.isDanger)
        kind.name: sign(kindIcon(kind), RescueTone.warning)
      else if (kind.isSafe)
        // Only a shelter can be full or closed.
        for (final isOpen in [true, if (kind == PlaceKind.shelter) false])
          for (final isDoubtful in const [false, true])
            safeSignName(kind, isOpen: isOpen, isDoubtful: isDoubtful): sign(
              kindIcon(kind),
              isOpen ? RescueTone.safe : RescueTone.info,
              isDoubtful: isDoubtful,
            ),
    for (final type in [null, ...IncidentType.values])
      emergencySignName(type?.name): sign(
        RescueIcons.forIncident(type?.name),
        RescueTone.forIncident(type?.name),
      ),
    'point': sign(RescueIcons.place, RescueTone.info),
    '${MapSources.safe}-group': GroupSign(
      ground: RescueColors.green,
      edge: colors.surface,
    ),
    '${MapSources.emergencies}-group': GroupSign(
      ground: RescueColors.deep,
      edge: colors.surface,
    ),
    'here': const HereSign(),
    'stripes': const StripesSign(),
    for (final (name, icon) in [
      ('hospital', RescueIcons.hospital),
      ('pharmacy', RescueIcons.pharmacy),
      ('police', RescueIcons.police),
    ])
      'map-$name': PlaceSign(
        icon,
        ground: colors.surface,
        ink: colors.onSurfaceVariant,
        edge: colors.outlineVariant,
        extent: 20,
      ),
  };
}

/// A place, as [ToneSign] shows it in a list, with an edge against the map.
@immutable
class PlaceSign extends MapSign {
  const PlaceSign(
    this.icon, {
    required this.ground,
    required this.ink,
    required this.edge,
    this.isDoubtful = false,
    this.extent = 40,
  });

  final IconData icon;
  final Color ground;
  final Color ink;
  final Color edge;

  /// Nobody confirmed it lately.
  final bool isDoubtful;
  final double extent;

  @override
  Size get size => Size.square(extent);

  @override
  void paint(Canvas canvas) {
    final edgeWidth = extent / 16;
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(extent / 4),
    );
    canvas
      ..drawRRect(box, Paint()..color = edge)
      ..drawRRect(box.deflate(edgeWidth), Paint()..color = ground);
    _paintIcon(canvas, icon, ink, extent * .6, size.center(Offset.zero));
    if (!isDoubtful) return;
    final corner = Offset(extent - 8, 8);
    canvas
      ..drawCircle(corner, 8, Paint()..color = RescueColors.ink)
      ..drawCircle(corner, 7, Paint()..color = RescueColors.yellow);
    _paintIcon(canvas, RescueIcons.doubt, RescueColors.ink, 13, corner);
  }

  @override
  bool operator ==(Object other) =>
      other is PlaceSign &&
      other.icon == icon &&
      other.ground == ground &&
      other.ink == ink &&
      other.edge == edge &&
      other.isDoubtful == isDoubtful &&
      other.extent == extent;

  @override
  int get hashCode => Object.hash(icon, ground, ink, edge, isDoubtful, extent);
}

/// Behind the number of several places. It is round, so that nobody takes it for
/// one of them.
@immutable
class GroupSign extends MapSign {
  const GroupSign({required this.ground, required this.edge});

  final Color ground;
  final Color edge;

  @override
  Size get size => const Size.square(44);

  @override
  void paint(Canvas canvas) => canvas
    ..drawCircle(const Offset(22, 22), 22, Paint()..color = edge)
    ..drawCircle(const Offset(22, 22), 19, Paint()..color = ground);

  @override
  bool operator ==(Object other) =>
      other is GroupSign && other.ground == ground && other.edge == edge;

  @override
  int get hashCode => Object.hash(ground, edge);
}

/// Where the person is, as most maps show it.
class HereSign extends MapSign {
  const HereSign();

  @override
  Size get size => const Size.square(26);

  @override
  void paint(Canvas canvas) => canvas
    ..drawCircle(const Offset(13, 13), 13, Paint()..color = RescueColors.ink)
    ..drawCircle(const Offset(13, 13), 12, Paint()..color = RescueColors.paper)
    ..drawCircle(const Offset(13, 13), 8, Paint()..color = RescueColors.blue);
}

/// For areas. Each one joins the next on every side, and the map stays readable
/// between the stripes.
class StripesSign extends MapSign {
  const StripesSign();

  static const _extent = 16.0;

  @override
  Size get size => const Size.square(_extent);

  @override
  void paint(Canvas canvas) {
    final paint = Paint()
      ..color = RescueColors.yellow.withValues(alpha: .7)
      ..strokeWidth = _extent * .4;
    canvas.clipRect(Offset.zero & size);
    for (final start in const [-_extent, 0.0, _extent]) {
      canvas.drawLine(
        Offset(start - 2, _extent + 2),
        Offset(start + _extent + 2, -2),
        paint,
      );
    }
  }
}

void _paintIcon(
  Canvas canvas,
  IconData icon,
  Color color,
  double size,
  Offset center,
) {
  final glyph = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        inherit: false,
        color: color,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: size,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  glyph
    ..paint(canvas, center - glyph.size.center(Offset.zero))
    ..dispose();
}

import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_icons.dart';
import '../tokens/rescue_space.dart';
import '../tokens/rescue_tone.dart';

class MapPreview extends StatelessWidget {
  const MapPreview({super.key, this.height = 210});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: RescueColors.field,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: const Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: MapPreviewPainter())),
          Positioned(
            right: 16,
            top: 16,
            child: Icon(RescueIcons.compass, color: RescueColors.ink),
          ),
          Positioned(
            left: 92,
            top: 86,
            child: MapMarker(
              icon: RescueIcons.emergency,
              tone: RescueTone.critical,
            ),
          ),
          Positioned(
            right: 96,
            bottom: 78,
            child: MapMarker(icon: RescueIcons.hospital, tone: RescueTone.safe),
          ),
          Positioned(
            left: 148,
            bottom: 48,
            child: MapMarker(
              icon: RescueIcons.safePlace,
              tone: RescueTone.info,
            ),
          ),
        ],
      ),
    );
  }
}

class MapPreviewPainter extends CustomPainter {
  const MapPreviewPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final minor = Paint()
      ..color = RescueColors.hairline
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final water = Paint()
      ..color = RescueColors.nightQuiet
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(size.width * .08, size.height * .72),
      Offset(size.width * .92, size.height * .22),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .15, size.height * .24),
      Offset(size.width * .9, size.height * .68),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .02, size.height * .4),
      Offset(size.width * .78, size.height * .92),
      minor,
    );
    canvas.drawLine(
      Offset(size.width * .28, size.height * .08),
      Offset(size.width * .64, size.height * .96),
      minor,
    );
    canvas.drawLine(
      Offset(0, size.height * .9),
      Offset(size.width, size.height * .78),
      water,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class MapMarker extends StatelessWidget {
  const MapMarker({super.key, required this.icon, required this.tone});

  final IconData icon;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tone.ground(colors),
        border: Border.all(color: RescueColors.ink, width: RescueRule.frame),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: tone.onGround(colors), size: 22),
    );
  }
}

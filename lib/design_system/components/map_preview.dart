import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_colors.dart';
import '../tokens/rescue_tone.dart';
import 'tag.dart';

class MapPreview extends StatelessWidget {
  const MapPreview({super.key, this.height = 210});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFE5ECEF),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Stack(
        children: const [
          Positioned.fill(child: CustomPaint(painter: MapPreviewPainter())),
          Positioned(
            left: 16,
            top: 16,
            child: StateTag(
              icon: Icons.wifi_off_outlined,
              label: 'Offline map',
              tone: RescueTone.info,
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: Icon(Icons.explore_outlined, color: RescueColors.navy),
          ),
          Positioned(
            left: 92,
            top: 86,
            child: MapMarker(
              icon: Icons.emergency_outlined,
              tone: RescueTone.critical,
            ),
          ),
          Positioned(
            right: 96,
            bottom: 78,
            child: MapMarker(
              icon: Icons.local_hospital_outlined,
              tone: RescueTone.safe,
            ),
          ),
          Positioned(
            left: 148,
            bottom: 48,
            child: MapMarker(
              icon: Icons.shield_outlined,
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
      ..color = const Color(0xFFC6D3DA)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final water = Paint()
      ..color = const Color(0xFFAED0DD)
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
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tone.color,
        border: Border.all(color: Colors.white, width: 3),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }
}

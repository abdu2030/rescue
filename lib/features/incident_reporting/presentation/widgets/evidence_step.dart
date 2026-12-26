import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_tone.dart';

class EvidenceStep extends StatelessWidget {
  const EvidenceStep({
    super.key,
    required this.voice,
    required this.photo,
    required this.video,
    required this.onVoice,
    required this.onPhoto,
    required this.onVideo,
  });

  final bool voice;
  final bool photo;
  final bool video;
  final ValueChanged<bool> onVoice;
  final ValueChanged<bool> onPhoto;
  final ValueChanged<bool> onVideo;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        Text(
          'Optional evidence',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const InfoBand(
          icon: Icons.info_outline,
          title: 'Emergency details go first',
          body:
              'Media will be sent after the compact emergency report when the connection allows.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        EvidenceToggleTile(
          icon: Icons.mic_none_outlined,
          title: 'Voice note',
          subtitle: 'Estimated 420 KB, compressed for mesh transfer',
          value: voice,
          onChanged: onVoice,
        ),
        EvidenceToggleTile(
          icon: Icons.photo_camera_outlined,
          title: 'Photo',
          subtitle: 'Original kept securely; smaller copy sent first',
          value: photo,
          onChanged: onPhoto,
        ),
        EvidenceToggleTile(
          icon: Icons.videocam_outlined,
          title: 'Short video',
          subtitle: 'Large media may wait while critical details move first',
          value: video,
          onChanged: onVideo,
        ),
        const EvidenceToggleTile(
          icon: Icons.attach_file_outlined,
          title: 'Document',
          subtitle: 'No document selected',
          value: false,
          onChanged: null,
        ),
      ],
    );
  }
}

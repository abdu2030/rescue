import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/byte_size.dart';
import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/evidence_attachment.dart';
import '../controllers/evidence_controller.dart';
import '../evidence_text.dart';

class EvidenceStep extends StatelessWidget {
  const EvidenceStep({super.key, required this.controller});

  /// Null when encrypted storage is unavailable on this phone.
  final EvidenceController? controller;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller == null) {
      return const RescuePageScaffold(
        children: [
          _Heading(),
          InfoBand(
            icon: Icons.lock_outline,
            title: 'Evidence is unavailable',
            body:
                'This phone cannot store files securely right now. Continue with the report details.',
            tone: RescueTone.warning,
          ),
        ],
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => RescuePageScaffold(
        children: [
          const _Heading(),
          const InfoBand(
            icon: Icons.info_outline,
            title: 'Emergency details go first',
            body:
                'You can continue without evidence. Files are encrypted on this phone, and wait until after the report details.',
            tone: RescueTone.info,
          ),
          const SizedBox(height: 16),
          _EvidenceStatus(controller: controller),
          if (controller.attachments.isNotEmpty) ...[
            SectionTitle(
              'Added to this report (${controller.attachments.length} of ${controller.policy.maxFilesPerReport})',
            ),
            for (final attachment in controller.attachments)
              _EvidenceTile(
                key: ValueKey(attachment.attachmentId),
                attachment: attachment,
                controller: controller,
              ),
            const SizedBox(height: 16),
          ],
          const SectionTitle('Add evidence'),
          ..._addActions(controller),
        ],
      ),
    );
  }

  List<Widget> _addActions(EvidenceController controller) {
    final policy = controller.policy;
    final actions = <(IconData, String, String, VoidCallback)>[
      if (controller.hasCamera) ...[
        (
          Icons.photo_camera_outlined,
          'Take a photo',
          'Uses the camera',
          controller.takePhoto,
        ),
        (
          Icons.videocam_outlined,
          'Record a short video',
          'Up to ${policy.maxVideoDuration.inSeconds} seconds',
          controller.recordVideo,
        ),
      ],
      (
        Icons.mic_none_outlined,
        'Record a voice note',
        'Up to ${policy.maxVoiceNoteDuration.inMinutes} minutes',
        controller.startVoiceNote,
      ),
      (
        Icons.photo_library_outlined,
        'Choose a photo',
        'Up to ${formatByteSize(policy.maxPhotoBytes)}',
        controller.choosePhoto,
      ),
      (
        Icons.video_library_outlined,
        'Choose a video',
        'Up to ${formatByteSize(policy.maxVideoBytes)}, or compressed to fit',
        controller.chooseVideo,
      ),
      (
        Icons.audio_file_outlined,
        'Choose an audio file',
        'Up to ${formatByteSize(policy.maxAudioBytes)}',
        controller.chooseAudio,
      ),
      (
        Icons.attach_file_outlined,
        'Choose a document',
        'PDF, text, Word, or spreadsheet up to ${formatByteSize(policy.maxDocumentBytes)}',
        controller.chooseDocument,
      ),
    ];

    return [
      for (final (icon, title, subtitle, onTap) in actions)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ActionTile(
            icon: icon,
            title: title,
            subtitle: subtitle,
            onTap: controller.canAdd ? onTap : null,
          ),
        ),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        'Optional evidence',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    );
  }
}

class _EvidenceStatus extends StatelessWidget {
  const _EvidenceStatus({required this.controller});

  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final failure = controller.failure;
    final Widget? status = switch (controller.activity) {
      EvidenceActivity.recording => _RecordingPanel(controller: controller),
      EvidenceActivity.securing => const InfoBand(
        icon: Icons.enhanced_encryption_outlined,
        title: 'Encrypting the file',
        body: 'It is not saved yet. Keep the app open.',
        tone: RescueTone.info,
      ),
      _ when failure != null => InfoBand(
        icon: Icons.error_outline,
        title: 'Evidence was not added',
        body: evidenceFailureMessage(failure, controller.policy),
        tone: RescueTone.warning,
      ),
      _ when controller.isFull => InfoBand(
        icon: Icons.inventory_2_outlined,
        title: 'This report is full',
        body:
            'A report can have up to ${controller.policy.maxFilesPerReport} files. Remove one to add another.',
        tone: RescueTone.info,
      ),
      _ => null,
    };
    if (status == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        // The running clock would otherwise be announced every second.
        liveRegion: controller.activity != EvidenceActivity.recording,
        child: status,
      ),
    );
  }
}

class _RecordingPanel extends StatelessWidget {
  const _RecordingPanel({required this.controller});

  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final limit = formatRecordingTime(controller.policy.maxVoiceNoteDuration);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoBand(
          icon: Icons.mic_outlined,
          title: 'Recording voice note',
          body: '${formatRecordingTime(controller.recorded)} of $limit',
          tone: RescueTone.critical,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: controller.finishVoiceNote,
          icon: const Icon(Icons.stop_outlined),
          label: const Text('Stop and add'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: controller.discardVoiceNote,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Discard recording'),
        ),
      ],
    );
  }
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({
    super.key,
    required this.attachment,
    required this.controller,
  });

  final EvidenceAttachment attachment;
  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final kind = evidenceKindLabel(attachment.kind);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox.square(
        dimension: 56,
        child: attachment.hasThumbnail
            ? _Thumbnail(attachment: attachment, controller: controller)
            : Icon(_iconFor(attachment.kind), color: RescueColors.navy),
      ),
      title: Text(
        attachment.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        attachment.keepsOriginal
            ? '${evidenceSummary(attachment)}. Encrypted on this phone.'
            : '${evidenceSummary(attachment)}. Compressed copy encrypted on this phone. The original was too large to keep.',
      ),
      trailing: IconButton(
        tooltip: 'Remove ${kind.toLowerCase()}',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _confirmRemoval(context, kind.toLowerCase()),
      ),
    );
  }

  Future<void> _confirmRemoval(BuildContext context, String kind) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove this $kind?'),
        content: const Text(
          'It will be permanently deleted from RescueMesh on this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await controller.remove(attachment.attachmentId);
  }

  static IconData _iconFor(EvidenceKind kind) => switch (kind) {
    EvidenceKind.photo => Icons.photo_outlined,
    EvidenceKind.video => Icons.videocam_outlined,
    EvidenceKind.voiceNote => Icons.mic_none_outlined,
    EvidenceKind.audio => Icons.audio_file_outlined,
    EvidenceKind.document => Icons.description_outlined,
  };
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.attachment, required this.controller});

  final EvidenceAttachment attachment;
  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      _EvidenceTile._iconFor(attachment.kind),
      color: RescueColors.navy,
    );
    return FutureBuilder<Uint8List?>(
      future: controller.thumbnail(attachment.attachmentId),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return placeholder;
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => placeholder,
          ),
        );
      },
    );
  }
}

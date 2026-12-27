import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/byte_size.dart';
import '../../../../design_system/components/action_tile.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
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
            icon: RescueIcons.lock,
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
            icon: RescueIcons.info,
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
          RescueIcons.camera,
          'Take a photo',
          'Uses the camera',
          controller.takePhoto,
        ),
        (
          RescueIcons.video,
          'Record a short video',
          'Up to ${policy.maxVideoDuration.inSeconds} seconds',
          controller.recordVideo,
        ),
      ],
      (
        RescueIcons.microphone,
        'Record a voice note',
        'Up to ${policy.maxVoiceNoteDuration.inMinutes} minutes',
        controller.startVoiceNote,
      ),
      (
        RescueIcons.photoLibrary,
        'Choose a photo',
        'Up to ${formatByteSize(policy.maxPhotoBytes)}',
        controller.choosePhoto,
      ),
      (
        RescueIcons.videoLibrary,
        'Choose a video',
        'Up to ${formatByteSize(policy.maxVideoBytes)}, or compressed to fit',
        controller.chooseVideo,
      ),
      (
        RescueIcons.audio,
        'Choose an audio file',
        'Up to ${formatByteSize(policy.maxAudioBytes)}',
        controller.chooseAudio,
      ),
      (
        RescueIcons.attachment,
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
      child: const ScreenHeading('Optional evidence'),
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
        icon: RescueIcons.encrypting,
        title: 'Encrypting the file',
        body: 'It is not saved yet. Keep the app open.',
        tone: RescueTone.info,
      ),
      _ when failure != null => InfoBand(
        icon: RescueIcons.problem,
        title: 'Evidence was not added',
        body: evidenceFailureMessage(failure, controller.policy),
        tone: RescueTone.warning,
      ),
      _ when controller.isFull => InfoBand(
        icon: RescueIcons.full,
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
          icon: RescueIcons.microphone,
          title: 'Recording voice note',
          body: '${formatRecordingTime(controller.recorded)} of $limit',
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: controller.finishVoiceNote,
          icon: const Icon(RescueIcons.stop),
          label: const Text('Stop and add'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: controller.discardVoiceNote,
          icon: const Icon(RescueIcons.delete),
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
            : Icon(_iconFor(attachment.kind)),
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
        icon: const Icon(RescueIcons.delete),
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
    EvidenceKind.photo => RescueIcons.photo,
    EvidenceKind.video => RescueIcons.video,
    EvidenceKind.voiceNote => RescueIcons.microphone,
    EvidenceKind.audio => RescueIcons.audio,
    EvidenceKind.document => RescueIcons.document,
  };
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.attachment, required this.controller});

  final EvidenceAttachment attachment;
  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(_EvidenceTile._iconFor(attachment.kind));
    return FutureBuilder<Uint8List?>(
      future: controller.thumbnail(attachment.attachmentId),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return placeholder;
        return ClipRRect(
          borderRadius: RescueCorner.pressable,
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

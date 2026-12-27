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
import '../../../../l10n/texts.dart';
import '../../domain/entities/evidence_attachment.dart';
import '../controllers/evidence_controller.dart';
import '../evidence_text.dart';

class EvidenceStep extends StatelessWidget {
  const EvidenceStep({super.key, required this.controller});

  /// Null when encrypted storage is unavailable on this phone.
  final EvidenceController? controller;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final controller = this.controller;
    if (controller == null) {
      return RescuePageScaffold(
        children: [
          const _Heading(),
          InfoBand(
            icon: RescueIcons.lock,
            title: texts.evidenceUnavailable,
            body: texts.evidenceUnavailableNote,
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
          InfoBand(
            icon: RescueIcons.info,
            title: texts.evidenceLater,
            body: texts.evidenceLaterNote,
            tone: RescueTone.info,
          ),
          const SizedBox(height: 16),
          _EvidenceStatus(controller: controller),
          if (controller.attachments.isNotEmpty) ...[
            SectionTitle(
              texts.evidenceAdded(
                controller.attachments.length,
                controller.policy.maxFilesPerReport,
              ),
            ),
            for (final attachment in controller.attachments)
              _EvidenceTile(
                key: ValueKey(attachment.attachmentId),
                attachment: attachment,
                controller: controller,
              ),
            const SizedBox(height: 16),
          ],
          SectionTitle(texts.evidenceAdd),
          ..._addActions(controller, texts),
        ],
      ),
    );
  }

  List<Widget> _addActions(
    EvidenceController controller,
    RescueLocalizations texts,
  ) {
    final policy = controller.policy;
    final actions = <(IconData, String, String, VoidCallback)>[
      if (controller.hasCamera) ...[
        (
          RescueIcons.camera,
          texts.evidenceTakePhoto,
          texts.evidenceTakePhotoNote,
          controller.takePhoto,
        ),
        (
          RescueIcons.video,
          texts.evidenceRecordVideo,
          texts.evidenceSeconds(policy.maxVideoDuration.inSeconds),
          controller.recordVideo,
        ),
      ],
      (
        RescueIcons.microphone,
        texts.evidenceRecordVoice,
        texts.evidenceMinutes(policy.maxVoiceNoteDuration.inMinutes),
        controller.startVoiceNote,
      ),
      (
        RescueIcons.photoLibrary,
        texts.evidenceChoosePhoto,
        texts.evidenceUpTo(formatByteSize(policy.maxPhotoBytes)),
        controller.choosePhoto,
      ),
      (
        RescueIcons.videoLibrary,
        texts.evidenceChooseVideo,
        texts.evidenceVideoUpTo(formatByteSize(policy.maxVideoBytes)),
        controller.chooseVideo,
      ),
      (
        RescueIcons.audio,
        texts.evidenceChooseAudio,
        texts.evidenceUpTo(formatByteSize(policy.maxAudioBytes)),
        controller.chooseAudio,
      ),
      (
        RescueIcons.attachment,
        texts.evidenceChooseDocument,
        texts.evidenceDocumentUpTo(formatByteSize(policy.maxDocumentBytes)),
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
    final texts = context.texts;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ScreenHeading(texts.evidenceHeading),
    );
  }
}

class _EvidenceStatus extends StatelessWidget {
  const _EvidenceStatus({required this.controller});

  final EvidenceController controller;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final failure = controller.failure;
    final Widget? status = switch (controller.activity) {
      EvidenceActivity.recording => _RecordingPanel(controller: controller),
      EvidenceActivity.securing => InfoBand(
        icon: RescueIcons.encrypting,
        title: texts.evidenceEncrypting,
        body: texts.evidenceEncryptingNote,
        tone: RescueTone.info,
      ),
      _ when failure != null => InfoBand(
        icon: RescueIcons.problem,
        title: texts.evidenceNotAdded,
        body: evidenceFailureMessage(texts, failure, controller.policy),
        tone: RescueTone.warning,
      ),
      _ when controller.isFull => InfoBand(
        icon: RescueIcons.full,
        title: texts.evidenceFull,
        body: texts.evidenceTooMany(controller.policy.maxFilesPerReport),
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
    final texts = context.texts;
    final limit = formatRecordingTime(controller.policy.maxVoiceNoteDuration);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoBand(
          icon: RescueIcons.microphone,
          title: texts.evidenceRecording,
          body: texts.evidenceRecorded(
            formatRecordingTime(controller.recorded),
            limit,
          ),
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: controller.finishVoiceNote,
          icon: const Icon(RescueIcons.stop),
          label: Text(texts.evidenceStop),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: controller.discardVoiceNote,
          icon: const Icon(RescueIcons.delete),
          label: Text(texts.evidenceDiscard),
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
    final texts = context.texts;
    final summary = evidenceSummary(texts, attachment);
    final kind = attachment.kind.name;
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
            ? texts.evidenceStored(summary)
            : texts.evidenceStoredSmaller(summary),
      ),
      trailing: IconButton(
        tooltip: texts.evidenceRemove(kind),
        icon: const Icon(RescueIcons.delete),
        onPressed: () => _confirmRemoval(context, kind),
      ),
    );
  }

  Future<void> _confirmRemoval(BuildContext context, String kind) async {
    final texts = context.texts;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(texts.evidenceRemoveQuestion(kind)),
        content: Text(texts.evidenceRemoveNote),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(texts.evidenceKeep),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(texts.evidenceRemoveConfirm),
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

import 'package:material_ui/material_ui.dart';

import '../../design_system/components/tag.dart';
import '../../design_system/tokens/rescue_icons.dart';
import '../../design_system/tokens/rescue_space.dart';
import '../../design_system/tokens/rescue_tone.dart';
import '../../l10n/texts.dart';
import 'foundation_status.dart';

class FoundationStatusBar extends StatelessWidget {
  const FoundationStatusBar({
    super.key,
    required this.controller,
    required this.onTap,
  });

  final FoundationStatusController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        final texts = context.texts;
        return Semantics(
          container: true,
          liveRegion: true,
          button: true,
          onTapHint: texts.statusHint,
          label: texts.statusLabel,
          child: Material(
            shape: Border(
              bottom: BorderSide(
                color: Theme.of(context).colorScheme.outline,
                width: RescueRule.part,
              ),
            ),
            color: Theme.of(context).colorScheme.surface,
            child: InkWell(
              onTap: onTap,
              child: SafeArea(
                top: false,
                bottom: false,
                minimum: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(child: _tags(snapshot, texts)),
                    const Icon(RescueIcons.next),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tags(FoundationStatusSnapshot snapshot, RescueLocalizations texts) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _StatusTag(
          label: _internetLabel(snapshot.internet, texts),
          icon: _internetIcon(snapshot.internet),
          tone: _internetTone(snapshot.internet),
        ),
        _StatusTag(
          label: _meshLabel(snapshot.mesh, texts),
          icon: _meshIcon(snapshot.mesh),
          tone: _meshTone(snapshot.mesh),
        ),
        _StatusTag(
          label: _syncLabel(snapshot, texts),
          icon: _syncIcon(snapshot.sync),
          tone: _syncTone(snapshot.sync),
        ),
        if (snapshot.isSpaceLow)
          _StatusTag(
            label: texts.spaceLow,
            icon: RescueIcons.storage,
            tone: RescueTone.warning,
          ),
      ],
    );
  }

  String _internetLabel(
    InternetReachability reachability,
    RescueLocalizations texts,
  ) {
    return switch (reachability) {
      InternetReachability.unknown => texts.internetUnknown,
      InternetReachability.offline => texts.internetOffline,
      InternetReachability.limited => texts.internetLimited,
      InternetReachability.online => texts.internetOnline,
    };
  }

  IconData _internetIcon(InternetReachability reachability) {
    return switch (reachability) {
      InternetReachability.unknown => RescueIcons.unknown,
      InternetReachability.offline => RescueIcons.noInternet,
      InternetReachability.limited => RescueIcons.weakInternet,
      InternetReachability.online => RescueIcons.internet,
    };
  }

  RescueTone _internetTone(InternetReachability reachability) {
    return switch (reachability) {
      InternetReachability.unknown => RescueTone.info,
      InternetReachability.offline => RescueTone.warning,
      InternetReachability.limited => RescueTone.info,
      InternetReachability.online => RescueTone.safe,
    };
  }

  String _meshLabel(MeshReachability reachability, RescueLocalizations texts) {
    return switch (reachability) {
      MeshReachability.unavailable => texts.meshUnavailable,
      MeshReachability.searching => texts.meshSearching,
      MeshReachability.connected => texts.meshConnected,
    };
  }

  IconData _meshIcon(MeshReachability reachability) {
    return switch (reachability) {
      MeshReachability.unavailable => RescueIcons.network,
      MeshReachability.searching => RescueIcons.searching,
      MeshReachability.connected => RescueIcons.network,
    };
  }

  RescueTone _meshTone(MeshReachability reachability) {
    return switch (reachability) {
      MeshReachability.unavailable => RescueTone.warning,
      MeshReachability.searching => RescueTone.info,
      MeshReachability.connected => RescueTone.safe,
    };
  }

  String _syncLabel(
    FoundationStatusSnapshot snapshot,
    RescueLocalizations texts,
  ) {
    return switch (snapshot.sync) {
      SyncActivity.unknown => texts.syncUnknown,
      SyncActivity.idle => texts.syncIdle,
      SyncActivity.queued => texts.syncQueued(snapshot.queuedOutboundCount),
      SyncActivity.running => texts.syncRunning,
      SyncActivity.blocked => texts.syncBlocked,
      SyncActivity.incomplete => texts.syncIncomplete,
    };
  }

  IconData _syncIcon(SyncActivity activity) {
    return switch (activity) {
      SyncActivity.unknown => RescueIcons.unknown,
      SyncActivity.idle => RescueIcons.done,
      SyncActivity.queued => RescueIcons.waiting,
      SyncActivity.running => RescueIcons.sync,
      SyncActivity.blocked ||
      SyncActivity.incomplete => RescueIcons.syncProblem,
    };
  }

  RescueTone _syncTone(SyncActivity activity) {
    return switch (activity) {
      SyncActivity.unknown => RescueTone.info,
      SyncActivity.idle => RescueTone.safe,
      SyncActivity.queued || SyncActivity.incomplete => RescueTone.warning,
      SyncActivity.running => RescueTone.info,
      SyncActivity.blocked => RescueTone.critical,
    };
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({
    required this.label,
    required this.icon,
    required this.tone,
  });

  final String label;
  final IconData icon;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: StateTag(icon: icon, label: label, tone: tone),
      ),
    );
  }
}

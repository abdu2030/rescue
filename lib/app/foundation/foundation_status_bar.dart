import 'package:material_ui/material_ui.dart';

import '../../design_system/components/tag.dart';
import '../../design_system/tokens/rescue_tone.dart';
import '../localization/rescue_localizations.dart';
import 'foundation_status.dart';

class FoundationStatusBar extends StatelessWidget {
  const FoundationStatusBar({super.key, required this.controller});

  final FoundationStatusController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final snapshot = controller.snapshot;
        final localizations = RescueLocalizations.of(context);
        return Semantics(
          container: true,
          liveRegion: true,
          label: localizations.foundationStatusLabel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _StatusTag(
                        label: _internetLabel(snapshot.internet, localizations),
                        icon: _internetIcon(snapshot.internet),
                        tone: _internetTone(snapshot.internet),
                      ),
                      _StatusTag(
                        label: _meshLabel(snapshot.mesh, localizations),
                        icon: _meshIcon(snapshot.mesh),
                        tone: _meshTone(snapshot.mesh),
                      ),
                      _StatusTag(
                        label: _syncLabel(snapshot.sync, localizations),
                        icon: _syncIcon(snapshot.sync),
                        tone: _syncTone(snapshot.sync),
                      ),
                      if (snapshot.queuedOutboundCount > 0)
                        _StatusTag(
                          label: '${snapshot.queuedOutboundCount} queued',
                          icon: Icons.outbox_outlined,
                          tone: RescueTone.warning,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _internetLabel(
    InternetReachability reachability,
    RescueLocalizations localizations,
  ) {
    return switch (reachability) {
      InternetReachability.offline => localizations.internetOffline,
      InternetReachability.limited => localizations.internetLimited,
      InternetReachability.online => localizations.internetOnline,
    };
  }

  IconData _internetIcon(InternetReachability reachability) {
    return switch (reachability) {
      InternetReachability.offline => Icons.wifi_off_outlined,
      InternetReachability.limited => Icons.signal_wifi_bad_outlined,
      InternetReachability.online => Icons.wifi_outlined,
    };
  }

  RescueTone _internetTone(InternetReachability reachability) {
    return switch (reachability) {
      InternetReachability.offline => RescueTone.warning,
      InternetReachability.limited => RescueTone.info,
      InternetReachability.online => RescueTone.safe,
    };
  }

  String _meshLabel(
    MeshReachability reachability,
    RescueLocalizations localizations,
  ) {
    return switch (reachability) {
      MeshReachability.unavailable => localizations.meshUnavailable,
      MeshReachability.searching => localizations.meshSearching,
      MeshReachability.connected => localizations.meshConnected,
    };
  }

  IconData _meshIcon(MeshReachability reachability) {
    return switch (reachability) {
      MeshReachability.unavailable => Icons.hub_outlined,
      MeshReachability.searching => Icons.travel_explore_outlined,
      MeshReachability.connected => Icons.hub_outlined,
    };
  }

  RescueTone _meshTone(MeshReachability reachability) {
    return switch (reachability) {
      MeshReachability.unavailable => RescueTone.warning,
      MeshReachability.searching => RescueTone.info,
      MeshReachability.connected => RescueTone.safe,
    };
  }

  String _syncLabel(SyncActivity activity, RescueLocalizations localizations) {
    return switch (activity) {
      SyncActivity.idle => localizations.syncIdle,
      SyncActivity.queued => localizations.syncQueued,
      SyncActivity.running => localizations.syncRunning,
      SyncActivity.blocked => localizations.syncBlocked,
    };
  }

  IconData _syncIcon(SyncActivity activity) {
    return switch (activity) {
      SyncActivity.idle => Icons.check_circle_outline,
      SyncActivity.queued => Icons.schedule_send_outlined,
      SyncActivity.running => Icons.sync_outlined,
      SyncActivity.blocked => Icons.sync_problem_outlined,
    };
  }

  RescueTone _syncTone(SyncActivity activity) {
    return switch (activity) {
      SyncActivity.idle => RescueTone.safe,
      SyncActivity.queued => RescueTone.warning,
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

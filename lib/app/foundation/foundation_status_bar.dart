import 'package:material_ui/material_ui.dart';

import '../../design_system/components/status_line.dart';
import '../../l10n/texts.dart';
import 'foundation_status.dart';

/// The line at the top of the start screens.
class FoundationStatusBar extends StatelessWidget {
  const FoundationStatusBar({
    super.key,
    required this.controller,
    required this.onTap,
    this.actions = const [],
  });

  final FoundationStatusController controller;
  final VoidCallback onTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final texts = context.texts;
      final problem = _problem(texts, controller.snapshot);
      return StatusLine(
        [?problem, ..._state(texts, controller.snapshot)].join(' '),
        isProblem: problem != null,
        hint: texts.statusHint,
        onTap: onTap,
        actions: actions,
      );
    },
  );

  /// Only the worst one. A tap shows all of them.
  String? _problem(
    RescueLocalizations texts,
    FoundationStatusSnapshot snapshot,
  ) => switch (snapshot.sync) {
    SyncActivity.blocked => texts.statusCannotSave,
    SyncActivity.incomplete => texts.statusMissing,
    _ => snapshot.isSpaceLow ? texts.statusSpaceLow : null,
  };

  List<String> _state(
    RescueLocalizations texts,
    FoundationStatusSnapshot snapshot,
  ) => [
    switch (snapshot.internet) {
      InternetReachability.unknown => texts.statusInternetUnknown,
      InternetReachability.offline => texts.statusNoInternet,
      InternetReachability.limited => texts.statusInternetUnsure,
      InternetReachability.online => texts.statusInternet,
    },
    // The number can be too low when reports may be missing.
    if (snapshot.sync == SyncActivity.queued)
      texts.statusWaiting(snapshot.queuedOutboundCount),
    // Last, because very large text may cut off the end.
    if (snapshot.phonesNearby case final count?) texts.statusPhones(count),
  ];
}

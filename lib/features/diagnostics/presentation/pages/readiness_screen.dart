import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/entities/nearby_status.dart';
import '../../domain/entities/phone_status.dart';
import '../../domain/entities/server_status.dart';
import '../controllers/phone_status_controller.dart';
import '../readiness_texts.dart';
import '../widgets/readiness_tile.dart';
import 'diagnostic_export_screen.dart';

/// Answers "Is this phone ready?" with yes or no per question.
class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({
    super.key,
    required this.controller,
    required this.readNearby,
    required this.readServer,
    required this.onMyReports,
    required this.givesPosition,
    required this.askForPosition,
    required this.onNearbyPhones,
  });

  final PhoneStatusController controller;
  final NearbyStatus Function() readNearby;

  /// Null when this version knows no server.
  final ServerStatus? Function() readServer;
  final VoidCallback onMyReports;

  /// The person wants that an SOS says where they are.
  final bool givesPosition;

  /// Lets Android ask the person.
  final Future<PositionAccess> Function() askForPosition;
  final VoidCallback onNearbyPhones;

  @override
  State<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends State<ReadinessScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.refresh());
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final status = widget.controller.status;
        return RescueDetailPage(
          title: texts.readinessTitle,
          children: status == null
              ? [
                  LinearProgressIndicator(
                    semanticsLabel: texts.readinessChecking,
                  ),
                ]
              : _answers(status),
        );
      },
    );
  }

  ReportTravel get _travel => ReportTravel.of(context);

  /// Nobody has to allow something that they do not want.
  Iterable<ReadinessCheck> _checks(PhoneStatus status) => status.checks.where(
    (check) => check.topic != ReadinessTopic.position || widget.givesPosition,
  );

  List<Widget> _answers(PhoneStatus status) => [
    _summary(status),
    for (final check in _checks(status))
      ReadinessTile(
        question: readinessQuestion(context.texts, check.topic),
        explanation: readinessExplanation(
          context.texts,
          check,
          status,
          _travel,
        ),
        isReady: check.isReady,
        fixLabel: readinessFix(context.texts, check.topic, status.device),
        onFix: () => _fix(check.topic, status.device),
      ),
    // No question: a phone can be ready without anybody around it.
    SignRow(
      icon: RescueIcons.network,
      title: context.texts.nearbyPhones,
      details: [
        if (_travel.works)
          context.texts.travelNearbyNote
        else
          context.texts.nearbyNote,
        if (status.stored case StoredStatus(
          :final carriedReports,
        ) when carriedReports > 0)
          context.texts.travelCarried(carriedReports),
      ],
      onTap: widget.onNearbyPhones,
    ),
    if (widget.readServer() case final server?)
      SignRow(
        icon: RescueIcons.coordinationCentre,
        title: context.texts.serverTitle,
        details: _server(server, status.checkedAt),
      ),
    const SizedBox(height: 16),
    OutlinedButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DiagnosticExportScreen(
            status: status,
            nearby: widget.readNearby(),
            server: widget.readServer(),
            diagnostics: widget.controller.diagnostics,
          ),
        ),
      ),
      icon: const Icon(RescueIcons.document),
      label: Text(context.texts.diagnosticCreate),
    ),
  ];

  List<String> _server(ServerStatus server, DateTime now) {
    final texts = context.texts;
    final answeredAt = server.answeredAt;
    final problem = serverProblemText(texts, server.problem);
    return [
      ?problem,
      if (server.nextTryAt case final time?)
        texts.serverNextTry(clockText(context, time, now)),
      if (answeredAt != null)
        texts.serverAnswered(timeText(context, answeredAt, now))
      else if (problem == null)
        texts.serverNotAsked,
    ];
  }

  Widget _summary(PhoneStatus status) {
    final texts = context.texts;
    final checks = _checks(status);
    final open = checks.where((check) => check.isReady == false).length;
    if (!status.canSave) {
      return InfoBand(
        icon: RescueIcons.problem,
        title: texts.phoneCannotSave,
        body: texts.phoneCannotSaveNote,
        tone: RescueTone.critical,
      );
    }
    if (checks.any((check) => check.isReady == null) && open == 0) {
      return InfoBand(
        icon: RescueIcons.unknown,
        title: texts.phoneNotChecked,
        body: texts.phoneCanSave,
        tone: RescueTone.info,
      );
    }
    if (open == 0) {
      return InfoBand(
        icon: RescueIcons.done,
        title: texts.phoneReady,
        body: texts.phoneCanSave,
        tone: RescueTone.safe,
      );
    }
    return InfoBand(
      icon: RescueIcons.info,
      title: texts.phoneThings(open),
      body: texts.phoneCanStillSave,
      tone: RescueTone.warning,
    );
  }

  Future<void> _fix(ReadinessTopic topic, DeviceReading device) async {
    final texts = context.texts;
    var access = device.position;
    if (topic == ReadinessTopic.position &&
        access == PositionAccess.needsPermission) {
      access = await widget.askForPosition();
      // Android does not ask a third time. Then only its settings are left.
      if (access != PositionAccess.blocked) return widget.controller.refresh();
    }
    final page = switch (topic) {
      ReadinessTopic.saving => null,
      ReadinessTopic.waiting => null,
      ReadinessTopic.space => SettingsPage.storage,
      ReadinessTopic.battery => SettingsPage.batterySaver,
      ReadinessTopic.internet => SettingsPage.internet,
      ReadinessTopic.position when access == PositionAccess.off =>
        SettingsPage.position,
      ReadinessTopic.position || ReadinessTopic.microphone => SettingsPage.app,
    };
    if (topic == ReadinessTopic.waiting) return widget.onMyReports();
    if (page == null) return widget.controller.refresh();

    final isOpen = await widget.controller.diagnostics.openSettings(page);
    if (isOpen || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(texts.fixFailed)));
  }
}

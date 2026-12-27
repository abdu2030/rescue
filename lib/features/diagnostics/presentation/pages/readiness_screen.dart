import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/entities/phone_status.dart';
import '../controllers/phone_status_controller.dart';
import '../readiness_texts.dart';
import '../widgets/readiness_tile.dart';
import 'diagnostic_export_screen.dart';

/// Answers "Is this phone ready?" with yes or no per question.
class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({
    super.key,
    required this.controller,
    required this.onMyReports,
  });

  final PhoneStatusController controller;
  final VoidCallback onMyReports;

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

  List<Widget> _answers(PhoneStatus status) => [
    _summary(status),
    for (final check in status.checks)
      ReadinessTile(
        question: readinessQuestion(context.texts, check.topic),
        explanation: readinessExplanation(context.texts, check, status),
        isReady: check.isReady,
        fixLabel: readinessFix(context.texts, check.topic),
        onFix: () => _fix(check.topic),
      ),
    InfoBand(
      icon: RescueIcons.network,
      title: context.texts.nearbyPhones,
      body: context.texts.nearbyNote,
      tone: RescueTone.info,
    ),
    const SizedBox(height: 16),
    OutlinedButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DiagnosticExportScreen(
            status: status,
            diagnostics: widget.controller.diagnostics,
          ),
        ),
      ),
      icon: const Icon(RescueIcons.document),
      label: Text(context.texts.diagnosticCreate),
    ),
  ];

  Widget _summary(PhoneStatus status) {
    final texts = context.texts;
    final open = status.checks.where((check) => check.isReady == false).length;
    if (!status.canSave) {
      return StatusStrip(
        icon: RescueIcons.problem,
        label: texts.phoneCannotSave,
        message: texts.phoneCannotSaveNote,
        tone: RescueTone.critical,
      );
    }
    if (status.checks.any((check) => check.isReady == null) && open == 0) {
      return StatusStrip(
        icon: RescueIcons.unknown,
        label: texts.phoneNotChecked,
        message: texts.phoneCanSave,
        tone: RescueTone.info,
      );
    }
    if (open == 0) {
      return StatusStrip(
        icon: RescueIcons.done,
        label: texts.phoneReady,
        message: texts.phoneCanSave,
        tone: RescueTone.safe,
      );
    }
    return StatusStrip(
      icon: RescueIcons.info,
      label: texts.phoneThings(open),
      message: texts.phoneCanStillSave,
      tone: RescueTone.warning,
    );
  }

  Future<void> _fix(ReadinessTopic topic) async {
    final texts = context.texts;
    final page = switch (topic) {
      ReadinessTopic.saving => null,
      ReadinessTopic.waiting => null,
      ReadinessTopic.space => SettingsPage.storage,
      ReadinessTopic.battery => SettingsPage.batterySaver,
      ReadinessTopic.internet => SettingsPage.internet,
      ReadinessTopic.microphone => SettingsPage.app,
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

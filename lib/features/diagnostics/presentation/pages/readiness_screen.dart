import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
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
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final status = widget.controller.status;
        return RescueDetailPage(
          title: 'Is this phone ready?',
          children: status == null
              ? const [
                  LinearProgressIndicator(semanticsLabel: 'Checking the phone'),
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
        question: readinessQuestion(check.topic),
        explanation: readinessExplanation(check, status),
        isReady: check.isReady,
        fixLabel: readinessFix(check.topic),
        onFix: () => _fix(check.topic),
      ),
    const InfoBand(
      icon: RescueIcons.network,
      title: 'Nearby phones',
      body:
          'Passing reports from phone to phone is not in this version yet. Reports stay on this phone.',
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
      label: const Text('Create a diagnostic report'),
    ),
  ];

  Widget _summary(PhoneStatus status) {
    final open = status.checks.where((check) => check.isReady == false).length;
    if (!status.canSave) {
      return const StatusStrip(
        icon: RescueIcons.problem,
        label: 'This phone cannot save an SOS right now',
        message: 'Call an official emergency number if you need help.',
        tone: RescueTone.critical,
      );
    }
    if (status.checks.any((check) => check.isReady == null) && open == 0) {
      return const StatusStrip(
        icon: RescueIcons.unknown,
        label: 'Not everything could be checked',
        message: 'You can save an SOS or a report.',
        tone: RescueTone.info,
      );
    }
    if (open == 0) {
      return const StatusStrip(
        icon: RescueIcons.done,
        label: 'This phone is ready',
        message: 'You can save an SOS or a report.',
        tone: RescueTone.safe,
      );
    }
    return StatusStrip(
      icon: RescueIcons.info,
      label: open == 1 ? '1 thing to look at' : '$open things to look at',
      message: 'You can still save an SOS or a report.',
      tone: RescueTone.warning,
    );
  }

  Future<void> _fix(ReadinessTopic topic) async {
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This page did not open. Look for it in the settings.'),
      ),
    );
  }
}

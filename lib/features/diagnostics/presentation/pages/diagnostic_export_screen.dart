import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/diagnostic_report.dart';
import '../../domain/entities/phone_status.dart';
import '../../domain/phone_diagnostics.dart';

/// Shows the complete report first, so that nothing leaves the phone unseen.
class DiagnosticExportScreen extends StatelessWidget {
  const DiagnosticExportScreen({
    super.key,
    required this.status,
    required this.diagnostics,
  });

  final PhoneStatus status;
  final PhoneDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final report = diagnosticReport(status);
    return RescueDetailPage(
      title: 'Diagnostic report',
      children: [
        const InfoBand(
          icon: RescueIcons.privacy,
          title: 'Nothing is sent by itself',
          body:
              'This is the whole report. It has no names, places, keys, or texts from your reports.',
          tone: RescueTone.info,
        ),
        const SizedBox(height: 16),
        SelectableText(report),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: () => _run(
                context,
                () => diagnostics.share(report),
                failure: 'There is no app to share with.',
              ),
              icon: const Icon(RescueIcons.share),
              label: const Text('Share'),
            ),
            OutlinedButton.icon(
              onPressed: () => _run(
                context,
                () => diagnostics.saveFile(report),
                success: 'The report is saved as a file.',
              ),
              icon: const Icon(RescueIcons.saveFile),
              label: const Text('Save as file'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<bool> Function() action, {
    String? success,
    String? failure,
  }) async {
    String? message;
    try {
      message = await action() ? success : failure;
    } on Object {
      message = 'That did not work. Nothing was saved.';
    }
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

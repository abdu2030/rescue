import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/diagnostic_report.dart';
import '../../domain/entities/nearby_status.dart';
import '../../domain/entities/server_status.dart';
import '../../domain/entities/phone_status.dart';
import '../../domain/phone_diagnostics.dart';

/// Shows the complete report first, so that nothing leaves the phone unseen.
class DiagnosticExportScreen extends StatelessWidget {
  const DiagnosticExportScreen({
    super.key,
    required this.status,
    required this.nearby,
    required this.server,
    required this.diagnostics,
  });

  final PhoneStatus status;
  final NearbyStatus nearby;
  final ServerStatus? server;
  final PhoneDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final report = diagnosticReport(status, nearby, server);
    return RescueDetailPage(
      title: texts.diagnosticTitle,
      children: [
        InfoBand(
          icon: RescueIcons.privacy,
          title: texts.diagnosticNotSent,
          body: texts.diagnosticNotSentNote,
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
                failure: texts.diagnosticNoApp,
              ),
              icon: const Icon(RescueIcons.share),
              label: Text(texts.diagnosticShare),
            ),
            OutlinedButton.icon(
              onPressed: () => _run(
                context,
                () => diagnostics.saveFile(report),
                success: texts.diagnosticSaved,
              ),
              icon: const Icon(RescueIcons.saveFile),
              label: Text(texts.diagnosticSave),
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
    final texts = context.texts;
    String? message;
    try {
      message = await action() ? success : failure;
    } on Object {
      message = texts.diagnosticFailed;
    }
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

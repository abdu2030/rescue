import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../../../position/domain/position_choice.dart';

/// What the phone keeps about a person, and for how long. It says only what this
/// version does, so it has no switches for what does not exist yet.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({
    super.key,
    required this.keepsDraftsFor,
    required this.keepsFilesFor,
    required this.hasAlerts,
    required this.hasAccounts,
    required this.sosPosition,
    required this.onSosPosition,
    required this.onMyReports,
  });

  final Duration keepsDraftsFor;
  final Duration keepsFilesFor;

  /// Whether this version asks a server for alerts and maps.
  final bool hasAlerts;

  /// Whether somebody can sign in with this version.
  final bool hasAccounts;

  /// How exactly an SOS says where the person is.
  final PositionChoice sosPosition;
  final VoidCallback onSosPosition;
  final VoidCallback onMyReports;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.privacyTitle,
      children: [
        SignRows(
          children: [
            for (final (icon, title, details) in [
              (
                RescueIcons.encrypting,
                texts.privacyEncrypted,
                [texts.privacyEncryptedNote],
              ),
              if (ReportTravel.of(context).works) ...[
                (
                  RescueIcons.phone,
                  texts.travelPrivacy,
                  [texts.travelPrivacyNote],
                ),
                if (ReportTravel.of(context).usesInternet)
                  (
                    RescueIcons.uploaded,
                    texts.onlinePrivacy,
                    [texts.onlinePrivacyNote],
                  ),
                (
                  RescueIcons.network,
                  texts.travelOthers,
                  [texts.travelOthersNote],
                ),
              ] else
                (
                  RescueIcons.savedHere,
                  texts.privacyOnlyHere,
                  [texts.privacyOnlyHereNote],
                ),
              if (hasAlerts) ...[
                (
                  RescueIcons.warning,
                  texts.privacyAlerts,
                  [texts.privacyAlertsNote],
                ),
                (RescueIcons.map, texts.privacyMaps, [texts.privacyMapsNote]),
              ],
              (RescueIcons.lock, texts.privacyLock, [texts.privacyLockNote]),
              (
                RescueIcons.identity,
                texts.privacyName,
                [texts.privacyNameNote],
              ),
              if (hasAccounts)
                (
                  RescueIcons.people,
                  texts.privacyAccount,
                  [texts.privacyAccountNote],
                ),
              (
                RescueIcons.here,
                texts.privacyPosition,
                [
                  texts.privacyPositionNote,
                  texts.sosPositionNow(switch (sosPosition) {
                    PositionChoice.roughly => texts.sosPositionRoughly,
                    PositionChoice.none => texts.sosPositionNever,
                    _ => texts.sosPositionExact,
                  }),
                ],
              ),
              (
                RescueIcons.delete,
                texts.privacyDeleted,
                [
                  texts.privacyDeletedDraft(keepsDraftsFor.inDays),
                  texts.privacyDeletedFiles(keepsFilesFor.inDays),
                ],
              ),
            ])
              SignRow(
                icon: icon,
                title: title,
                details: details,
                onTap: title == texts.privacyPosition ? onSosPosition : null,
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.edge),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: onMyReports,
            child: Text(texts.fixWaiting),
          ),
        ),
      ],
    );
  }
}

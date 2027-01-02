import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

/// Language first, then what the phone keeps, and how the app looks. Everything
/// here does something.
class MenuScreen extends StatelessWidget {
  const MenuScreen({
    super.key,
    required this.display,
    required this.onDisplay,
    required this.isLeftHanded,
    required this.onLeftHanded,
    required this.isNotKept,
    required this.onAlerts,
    required this.onMaps,
    required this.onPrivacy,
    required this.onReadiness,
    required this.onAccess,
  });

  final ThemeMode display;
  final ValueChanged<ThemeMode> onDisplay;
  final bool isLeftHanded;
  final ValueChanged<bool> onLeftHanded;

  /// The last choice could not be stored.
  final bool isNotKept;

  /// Null when this version cannot receive alerts.
  final VoidCallback? onAlerts;

  /// Null when this version cannot load maps.
  final VoidCallback? onMaps;
  final VoidCallback onPrivacy;
  final VoidCallback onReadiness;

  /// Null when this version has no accounts.
  final VoidCallback? onAccess;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.navMore,
      children: [
        SignRows(
          children: [
            SignRow(
              icon: RescueIcons.language,
              title: texts.menuLanguage,
              details: [texts.menuLanguageName],
              note: texts.menuLanguageNote,
            ),
            if (onAlerts != null)
              SignRow(
                icon: RescueIcons.warning,
                title: texts.navAlerts,
                details: [texts.menuAlertsNote],
                onTap: onAlerts,
              ),
            if (onMaps != null)
              SignRow(
                icon: RescueIcons.map,
                title: texts.mapsTitle,
                details: [texts.mapsSubtitle],
                onTap: onMaps,
              ),
            SignRow(
              icon: RescueIcons.privacy,
              title: texts.privacyTitle,
              details: [texts.privacySubtitle],
              onTap: onPrivacy,
            ),
            SignRow(
              icon: RescueIcons.readiness,
              title: texts.readinessTitle,
              details: [texts.readinessSubtitle],
              onTap: onReadiness,
            ),
            if (onAccess != null)
              SignRow(
                icon: RescueIcons.identity,
                title: texts.menuAccess,
                details: [texts.menuAccessNote],
                onTap: onAccess,
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.l),
        if (isNotKept) ...[
          InfoBand(
            icon: RescueIcons.warning,
            title: texts.menuNotKept,
            body: texts.menuNotKeptNote,
            tone: RescueTone.warning,
            isLive: true,
          ),
          const SizedBox(height: RescueSpace.l),
        ],
        SectionTitle(texts.menuHand),
        Choices(columns: 2, [
          for (final (isLeft, label) in [
            (true, texts.menuHandLeft),
            (false, texts.menuHandRight),
          ])
            Choice(
              label,
              isSelected: isLeft == isLeftHanded,
              onTap: () => onLeftHanded(isLeft),
            ),
        ]),
        const SizedBox(height: RescueSpace.l),
        SectionTitle(texts.menuDisplay),
        Choices([
          for (final (mode, icon, label) in [
            (ThemeMode.light, RescueIcons.day, texts.menuDisplayLight),
            (ThemeMode.dark, RescueIcons.night, texts.menuDisplayDark),
            (ThemeMode.system, RescueIcons.phone, texts.menuDisplayPhone),
          ])
            Choice(
              label,
              icon: icon,
              isSelected: mode == display,
              onTap: () => onDisplay(mode),
            ),
        ]),
      ],
    );
  }
}

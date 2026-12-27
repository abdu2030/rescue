import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/settings_tile.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../onboarding/onboarding.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({
    super.key,
    required this.isGuest,
    required this.onTheme,
    required this.onReadiness,
    required this.open,
  });

  final bool isGuest;
  final ValueChanged<ThemeMode> onTheme;
  final VoidCallback onReadiness;
  final ValueChanged<Widget> open;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const SectionTitle('Settings and privacy'),
        SettingTile(
          RescueIcons.privacy,
          'Privacy controls',
          'Location precision, identity sharing, data retention',
          () => open(const PrivacyScreen()),
        ),
        SettingTile(
          RescueIcons.otherPhones,
          'Trusted devices',
          'Review and revoke devices',
          () => open(const TrustedDevicesScreen()),
        ),
        SettingTile(
          RescueIcons.trusted,
          'Authentication and device',
          'Device key, app lock, registration, offline grace',
          () => open(const AuthenticationShellScreen()),
        ),
        SettingTile(
          RescueIcons.download,
          'Offline map downloads',
          'Manage regions, versions, expiry, and storage',
          () => open(const MapDownloadsScreen()),
        ),
        SettingTile(
          RescueIcons.readiness,
          'Is this phone ready?',
          'Space, battery, internet, permissions, and diagnostic report',
          onReadiness,
        ),
        SettingTile(
          RescueIcons.identity,
          'Organisation invitation',
          isGuest
              ? 'Sign in before joining an organisation'
              : 'Pending invitation from Red Cross field exercise',
          () => open(const InviteScreen()),
        ),
        const SizedBox(height: 16),
        const SectionTitle('Display mode'),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.light,
              label: Text('Light'),
              icon: Icon(RescueIcons.day),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              label: Text('Night'),
              icon: Icon(RescueIcons.night),
            ),
            ButtonSegment(
              value: ThemeMode.system,
              label: Text('System'),
              icon: Icon(RescueIcons.system),
            ),
          ],
          selected: const {ThemeMode.light},
          onSelectionChanged: (value) => onTheme(value.first),
        ),
      ],
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescueDetailPage(
      title: 'Privacy controls',
      children: [
        ToggleRow(
          'Use approximate location by default',
          'Share a less precise area unless exact help is needed.',
          true,
        ),
        ToggleRow(
          'Continuous operational tracking',
          'Off unless authorised field mode is active and you consent.',
          false,
        ),
        ToggleRow(
          'Minimal identity reporting',
          'Share only what is needed until authorised help responds.',
          true,
        ),
        ToggleRow(
          'Diagnostic data consent',
          'Send privacy-safe logs only when you choose to help improve reliability.',
          false,
        ),
        ToggleRow(
          'Biometric unlock',
          'Protect reports and responder information when reopening the app.',
          true,
        ),
      ],
    );
  }
}

class TrustedDevicesScreen extends StatelessWidget {
  const TrustedDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescueDetailPage(
      title: 'Trusted devices',
      children: [
        InfoBand(
          icon: RescueIcons.phone,
          title: 'This phone',
          body:
              'Pixel 6a field exercise device. Last trusted sync today at 14:12.',
          tone: RescueTone.safe,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: RescueIcons.refused,
          title: 'Lost device revoked',
          body:
              'Galaxy A12 was revoked by organisation admin. It cannot receive new authorised sync data.',
          tone: RescueTone.critical,
        ),
      ],
    );
  }
}

class MapDownloadsScreen extends StatelessWidget {
  const MapDownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RescueDetailPage(
      title: 'Offline map downloads',
      children: [
        MapDownloadTile(
          'Addis Ababa central',
          '184 MB',
          'v2026.08',
          'Ready, verified',
          1,
          RescueTone.safe,
        ),
        MapDownloadTile(
          'Oromia field exercise zone',
          '326 MB',
          'v2026.08',
          'Downloading on Wi-Fi only',
          .42,
          RescueTone.info,
        ),
        MapDownloadTile(
          'Old training package',
          '98 MB',
          'v2026.06',
          'Expired',
          1,
          RescueTone.warning,
        ),
      ],
    );
  }
}

class InviteScreen extends StatelessWidget {
  const InviteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescueDetailPage(
      title: 'Organisation invitation',
      children: [
        const ScreenHeading('Join a field organisation'),
        const SizedBox(height: 8),
        const Text(
          'Invitation codes are checked online and then saved for authorised offline use.',
        ),
        const SizedBox(height: 16),
        LabelledField(
          label: 'Invitation code',
          field: TextField(
            decoration: InputDecoration(hintText: 'Example: ADDIS-FIELD-2026'),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () {},
          icon: const Icon(RescueIcons.signIn),
          label: const Text('Verify invitation'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(RescueIcons.person),
          label: const Text('Continue as guest for emergency report'),
        ),
      ],
    );
  }
}

class MapDownloadTile extends StatelessWidget {
  const MapDownloadTile(
    this.region,
    this.size,
    this.version,
    this.state,
    this.progress,
    this.tone, {
    super.key,
  });

  final String region;
  final String size;
  final String version;
  final String state;
  final double progress;
  final RescueTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(region, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          StateTag(icon: RescueIcons.verified, label: state, tone: tone),
          const SizedBox(height: 8),
          Text('$size - $version - expires 30 Sep 2026'),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(RescueIcons.pause),
                label: const Text('Pause'),
              ),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(RescueIcons.delete),
                label: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

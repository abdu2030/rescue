import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/labelled_field.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/components/sign_row.dart';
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
        SignRows(
          children: [
            SignRow(
              icon: RescueIcons.privacy,
              title: 'Privacy controls',
              details: ['Location precision, identity sharing, data retention'],
              onTap: () => open(const PrivacyScreen()),
            ),
            SignRow(
              icon: RescueIcons.otherPhones,
              title: 'Trusted devices',
              details: ['Review and revoke devices'],
              onTap: () => open(const TrustedDevicesScreen()),
            ),
            SignRow(
              icon: RescueIcons.trusted,
              title: 'Authentication and device',
              details: ['Device key, app lock, registration, offline grace'],
              onTap: () => open(const AuthenticationShellScreen()),
            ),
            SignRow(
              icon: RescueIcons.download,
              title: 'Offline map downloads',
              details: ['Manage regions, versions, expiry, and storage'],
              onTap: () => open(const MapDownloadsScreen()),
            ),
            SignRow(
              icon: RescueIcons.readiness,
              title: 'Is this phone ready?',
              details: [
                'Space, battery, internet, permissions, and diagnostic report',
              ],
              onTap: onReadiness,
            ),
            SignRow(
              icon: RescueIcons.identity,
              title: 'Organisation invitation',
              details: [
                isGuest
                    ? 'Sign in before joining an organisation'
                    : 'Pending invitation from Red Cross field exercise',
              ],
              onTap: () => open(const InviteScreen()),
            ),
          ],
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
    return SignRow(
      icon: RescueIcons.map,
      title: region,
      details: [state, '$size - $version - expires 30 Sep 2026'],
      tone: tone,
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          LinearProgressIndicator(value: progress),
          Wrap(
            spacing: 8,
            runSpacing: 8,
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

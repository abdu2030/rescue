import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/metric_grid.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/settings_tile.dart';
import '../../../../design_system/components/tag.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../onboarding/onboarding.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({
    super.key,
    required this.isGuest,
    required this.onTheme,
    required this.open,
  });

  final bool isGuest;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<Widget> open;

  @override
  Widget build(BuildContext context) {
    return RescuePageScaffold(
      children: [
        const SectionTitle('Settings and privacy'),
        SettingTile(
          Icons.privacy_tip_outlined,
          'Privacy controls',
          'Location precision, identity sharing, data retention',
          () => open(const PrivacyScreen()),
        ),
        SettingTile(
          Icons.devices_other_outlined,
          'Trusted devices',
          'Review and revoke devices',
          () => open(const TrustedDevicesScreen()),
        ),
        SettingTile(
          Icons.verified_user_outlined,
          'Authentication and device',
          'Device key, app lock, registration, offline grace',
          () => open(const AuthenticationShellScreen()),
        ),
        SettingTile(
          Icons.download_for_offline_outlined,
          'Offline map downloads',
          'Manage regions, versions, expiry, and storage',
          () => open(const MapDownloadsScreen()),
        ),
        SettingTile(
          Icons.bug_report_outlined,
          'Diagnostics',
          'Connectivity, permissions, storage, and redacted export',
          () => open(const DiagnosticsScreen()),
        ),
        SettingTile(
          Icons.badge_outlined,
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
              icon: Icon(Icons.light_mode_outlined),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              label: Text('Night'),
              icon: Icon(Icons.dark_mode_outlined),
            ),
            ButtonSegment(
              value: ThemeMode.system,
              label: Text('System'),
              icon: Icon(Icons.settings_suggest_outlined),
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
          icon: Icons.phone_android_outlined,
          title: 'This phone',
          body:
              'Pixel 6a field exercise device. Last trusted sync today at 14:12.',
          tone: RescueTone.safe,
        ),
        SizedBox(height: 12),
        InfoBand(
          icon: Icons.block_outlined,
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

class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RescueDetailPage(
      title: 'Diagnostics',
      children: [
        const MetricGrid(
          items: [
            StatusMetric(
              Icons.bluetooth_disabled_outlined,
              'Bluetooth',
              'Permission needed',
              RescueTone.warning,
            ),
            StatusMetric(
              Icons.location_off_outlined,
              'Location',
              'Low accuracy',
              RescueTone.warning,
            ),
            StatusMetric(
              Icons.storage_outlined,
              'Storage',
              '2.3 GB free',
              RescueTone.safe,
            ),
            StatusMetric(
              Icons.sync_problem_outlined,
              'Sync',
              'Delayed',
              RescueTone.info,
            ),
          ],
        ),
        const SizedBox(height: 16),
        const InfoBand(
          icon: Icons.report_gmailerrorred_outlined,
          title: 'Nearby-device permission required',
          body:
              'Mesh sharing is unavailable. Emergency reports can still be saved on this phone.',
          tone: RescueTone.warning,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.ios_share_outlined),
          label: const Text('Export redacted diagnostics'),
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
        Text(
          'Join a field organisation',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Invitation codes are checked online and then saved for authorised offline use.',
        ),
        const SizedBox(height: 16),
        const TextField(
          decoration: InputDecoration(
            labelText: 'Invitation code',
            hintText: 'Example: ADDIS-FIELD-2026',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.login_outlined),
          label: const Text('Verify invitation'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.person_outline),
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
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(region, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          StateTag(icon: Icons.verified_outlined, label: state, tone: tone),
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
                icon: const Icon(Icons.pause_outlined),
                label: const Text('Pause'),
              ),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../tokens/rescue_icons.dart';

class SettingTile extends StatelessWidget {
  const SettingTile(
    this.icon,
    this.title,
    this.subtitle,
    this.onTap, {
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minVerticalPadding: 12,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(RescueIcons.next),
      onTap: onTap,
    );
  }
}

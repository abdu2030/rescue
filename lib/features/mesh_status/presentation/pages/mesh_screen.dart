import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../l10n/texts.dart';
import '../controllers/nearby_phones_controller.dart';
import '../widgets/nearby_state.dart';

class MeshScreen extends StatelessWidget {
  const MeshScreen({
    super.key,
    required this.nearby,
    required this.onSearch,
    required this.openPermissions,
    required this.onReadiness,
  });

  final NearbyPhonesController nearby;
  final ValueChanged<bool> onSearch;
  final Future<bool> Function() openPermissions;
  final VoidCallback onReadiness;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescuePageScaffold(
      children: [
        NearbyState(
          controller: nearby,
          onSearch: onSearch,
          openPermissions: openPermissions,
        ),
        SignRow(
          icon: RescueIcons.readiness,
          title: texts.readinessTitle,
          details: [texts.readinessSubtitle],
          onTap: onReadiness,
        ),
      ],
    );
  }
}

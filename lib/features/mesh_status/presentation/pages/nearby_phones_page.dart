import 'package:material_ui/material_ui.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../l10n/report_travel.dart';
import '../../../../l10n/texts.dart';
import '../controllers/nearby_phones_controller.dart';
import '../widgets/nearby_state.dart';
import '../widgets/phone_rows.dart';

/// Says what this phone needs to reach phones nearby, and why, before Android
/// asks. Nothing else in the app waits for the answer.
class NearbyPhonesPage extends StatelessWidget {
  const NearbyPhonesPage({
    super.key,
    required this.controller,
    required this.onSearch,
    required this.openPermissions,
  });

  final NearbyPhonesController controller;

  /// The person turned the search on or off.
  final ValueChanged<bool> onSearch;

  /// Returns false when the settings of the app did not open.
  final Future<bool> Function() openPermissions;

  @override
  Widget build(BuildContext context) => RescueDetailPage(
    title: context.texts.nearbyPhones,
    children: [
      NearbyState(
        controller: controller,
        onSearch: onSearch,
        openPermissions: openPermissions,
      ),
      const SizedBox(height: RescueSpace.edge),
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(
          spacing: RescueSpace.l,
          children: [
            if (controller.known.isNotEmpty) KnownPhoneRows(controller),
            SignRows(children: _facts(context.texts, ReportTravel.of(context))),
          ],
        ),
      ),
    ],
  );

  List<Widget> _facts(RescueLocalizations texts, ReportTravel travel) {
    final reading = controller.reading;
    final state = reading?.state;
    final isAsked = switch (state) {
      TransportState.needsPermission ||
      TransportState.permissionBlocked => true,
      _ => false,
    };
    return [
      for (final (icon, title, note) in [
        (RescueIcons.savedHere, texts.nearbyWithout, texts.nearbyWithoutNote),
        if (isAsked && reading!.asksForLocation)
          (
            RescueIcons.noPosition,
            texts.nearbyLocation,
            texts.nearbyLocationNote,
          ),
        if (travel.works)
          (RescueIcons.encrypting, texts.travelLocked, texts.travelLockedNote)
        else
          (RescueIcons.phone, texts.nearbyStays, texts.nearbyStaysNote),
        if (travel == ReportTravel.inPractice)
          (RescueIcons.warning, texts.travelPractice, texts.travelPracticeNote),
        if (state != TransportState.missingService) ...[
          (RescueIcons.time, texts.nearbyWhen, texts.nearbyWhenNote),
          (RescueIcons.lock, texts.nearbyEncrypted, texts.nearbyEncryptedNote),
          (RescueIcons.seen, texts.nearbySeen, texts.nearbySeenNote),
          (RescueIcons.privacy, texts.nearbyGoogle, texts.nearbyGoogleNote),
        ],
      ])
        SignRow(icon: icon, title: title, details: [note]),
    ];
  }
}

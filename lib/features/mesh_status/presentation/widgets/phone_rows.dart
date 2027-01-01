import 'package:material_ui/material_ui.dart';

import '../../../../core/device/supply_level.dart';
import '../../../../core/identifiers/short_code.dart';
import '../../../../core/protocol/phone_capabilities.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/known_phones.dart';
import '../controllers/nearby_phones_controller.dart';
import '../pages/compare_page.dart';

/// The phones that this one is connected to, and why one was turned away.
class ConnectedPhoneRows extends StatelessWidget {
  const ConnectedPhoneRows(this.controller, {super.key});

  final NearbyPhonesController controller;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      children: [
        for (final phone in controller.phones)
          _PhoneRow(
            controller: controller,
            deviceId: phone.device.deviceId,
            details: [
              texts.nearbyNumber(numberText(phone.code)),
              ..._shortages(texts, phone.capabilities),
            ],
          ),
        if (controller.lastRefusal case final reason?)
          SignRow(
            icon: RescueIcons.refused,
            title: texts.nearbyRefused,
            details: [
              switch (reason) {
                Refusal.otherVersion => texts.nearbyRefusedVersion,
                Refusal.notProven => texts.nearbyRefusedProof,
                Refusal.blocked => texts.nearbyRefusedBlocked,
                Refusal.silent => texts.nearbyRefusedSilent,
                Refusal.failed => texts.nearbyRefusedFailed,
              },
            ],
          ),
      ],
    );
  }
}

/// What makes a phone a bad carrier. Nothing when all is well.
List<String> _shortages(
  RescueLocalizations texts,
  PhoneCapabilities capabilities,
) => [
  ?switch (capabilities.battery) {
    SupplyLevel.critical => texts.nearbyBatteryCritical,
    SupplyLevel.low => texts.nearbyBatteryLow,
    SupplyLevel.enough || null => null,
  },
  ?switch (capabilities.space) {
    SupplyLevel.critical || SupplyLevel.low => texts.nearbySpaceLow,
    SupplyLevel.enough || null => null,
  },
];

/// Every phone that the person decided about, also when it is far away.
class KnownPhoneRows extends StatelessWidget {
  const KnownPhoneRows(this.controller, {super.key});

  final NearbyPhonesController controller;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(texts.nearbyKnown),
        SignRows(
          children: [
            for (final phone in controller.known)
              _PhoneRow(
                controller: controller,
                deviceId: phone.deviceId,
                note: texts.nearbySeenAt(
                  timeText(context, phone.seenAt, controller.now),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PhoneRow extends StatelessWidget {
  const _PhoneRow({
    required this.controller,
    required this.deviceId,
    this.details = const [],
    this.note,
  });

  final NearbyPhonesController controller;
  final String deviceId;
  final List<String> details;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return SignRow(
      icon: RescueIcons.phone,
      title: texts.nearbyPhone,
      code: shortCodeFor(deviceId),
      details: details,
      state: switch (controller.knownPhone(deviceId)?.trust) {
        _ when controller.isWithdrawn(deviceId) => SignState(
          texts.compareRevoked,
          icon: RescueIcons.refused,
          tone: RescueTone.warning,
        ),
        PhoneTrust.compared => SignState(
          texts.nearbyCompared,
          icon: RescueIcons.confirm,
          tone: RescueTone.safe,
        ),
        PhoneTrust.blocked => SignState(
          texts.nearbyTurnedAway,
          icon: RescueIcons.refused,
          tone: RescueTone.warning,
        ),
        null => SignState(
          texts.nearbyNotCompared,
          icon: RescueIcons.unknown,
          tone: RescueTone.info,
        ),
      },
      note: note,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ComparePage(controller: controller, deviceId: deviceId),
        ),
      ),
    );
  }
}

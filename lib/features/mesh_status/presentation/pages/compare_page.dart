import 'package:material_ui/material_ui.dart';

import '../../../../core/device/supply_level.dart';
import '../../../../core/identifiers/short_code.dart';
import '../../../../design_system/components/fact_strip.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/numbered_steps.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../design_system/tokens/rescue_type.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/known_phones.dart';
import '../../domain/phone_handshake.dart';
import '../controllers/nearby_phones_controller.dart';

/// Two people see here that nobody is between their phones. It is never needed
/// for an SOS or a report.
class ComparePage extends StatelessWidget {
  const ComparePage({
    super.key,
    required this.controller,
    required this.deviceId,
  });

  final NearbyPhonesController controller;

  /// The other phone.
  final String deviceId;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final label = shortCodeFor(deviceId);
    return RescueDetailPage(
      title: texts.compareTitle(label),
      titleSemantics: texts.compareTitle(
        label.replaceAll('-', '').split('').join(' '),
      ),
      children: [
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RescueSpace.edge,
            children: [
              ..._state(context, texts),
              if (_phone case final phone?) _WhatItSays(phone),
            ],
          ),
        ),
      ],
    );
  }

  /// Null while it is not connected.
  ProvenPhone? get _phone => controller.phones
      .where((phone) => phone.device.deviceId == deviceId)
      .firstOrNull;

  List<Widget> _state(BuildContext context, RescueLocalizations texts) {
    final known = controller.knownPhone(deviceId);
    final phone = _phone;
    if (controller.isWithdrawn(deviceId)) {
      return [
        InfoBand(
          icon: RescueIcons.refused,
          title: texts.compareRevoked,
          body: texts.compareRevokedNote,
          tone: RescueTone.warning,
          isLive: true,
        ),
      ];
    }
    return switch (known?.trust) {
      PhoneTrust.compared => [
        InfoBand(
          icon: RescueIcons.trusted,
          title: texts.compareKnown,
          body: texts.compareKnownNote(
            timeText(context, known!.decidedAt, controller.now),
          ),
          tone: RescueTone.safe,
          isLive: true,
        ),
        OutlinedButton(
          onPressed: () => _forget(context),
          child: Text(texts.compareForget),
        ),
      ],
      PhoneTrust.blocked => [
        InfoBand(
          icon: RescueIcons.refused,
          title: texts.compareAway,
          body: texts.compareAwayNote,
          tone: RescueTone.warning,
          isLive: true,
        ),
        OutlinedButton(
          onPressed: () => _forget(context),
          child: Text(texts.compareAllow),
        ),
      ],
      null when phone != null => _comparison(context, texts, phone),
      null => [
        InfoBand(
          icon: RescueIcons.network,
          title: texts.compareGone,
          body: texts.compareGoneNote,
          tone: RescueTone.info,
          isLive: true,
        ),
      ],
    };
  }

  List<Widget> _comparison(
    BuildContext context,
    RescueLocalizations texts,
    ProvenPhone phone,
  ) => [
    NumberedSteps([texts.compareGo, texts.compareOpen, texts.compareLook]),
    MediaQuery.withClampedTextScaling(
      maxScaleFactor: RescueType.maxScaleOfLargeText,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          numberText(phone.code),
          semanticsLabel: phone.code.split('').join(' '),
          style: Theme.of(context).textTheme.displayMedium,
        ),
      ),
    ),
    FilledButton(
      onPressed: () => _answer(context, phone, isSame: true),
      child: Text(texts.compareSame),
    ),
    OutlinedButton(
      onPressed: () => _answer(context, phone, isSame: false),
      child: Text(texts.compareDifferent),
    ),
    Text(texts.compareWhy),
  ];

  Future<void> _answer(
    BuildContext context,
    ProvenPhone phone, {
    required bool isSame,
  }) => _keep(context, controller.compare(phone, isSame: isSame));

  Future<void> _forget(BuildContext context) =>
      _keep(context, controller.forget(deviceId));

  Future<void> _keep(BuildContext context, Future<bool> answer) async {
    final isKept = await answer;
    if (isKept || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.texts.compareNotKept)));
  }
}

/// Helps to choose which phone should carry something. Nobody proved it.
class _WhatItSays extends StatelessWidget {
  const _WhatItSays(this.phone);

  final ProvenPhone phone;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    String word(SupplyLevel? level) => switch (level) {
      SupplyLevel.enough => texts.levelEnough,
      SupplyLevel.low => texts.levelLow,
      SupplyLevel.critical => texts.levelCritical,
      null => texts.levelUnknown,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(texts.compareSays),
        FactStrip([
          Fact(word(phone.capabilities.battery), texts.factBattery),
          Fact(word(phone.capabilities.space), texts.factSpace),
        ]),
      ],
    );
  }
}

/// "482 913" is easier to compare than "482913", and stays on one line.
String numberText(String code) =>
    '${code.substring(0, 3)}\u00a0${code.substring(3)}';

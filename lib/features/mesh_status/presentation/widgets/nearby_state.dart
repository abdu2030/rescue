import 'package:material_ui/material_ui.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../controllers/nearby_phones_controller.dart';
import 'phone_rows.dart';

/// Whether this phone finds others, and the one button that helps next.
class NearbyState extends StatelessWidget {
  const NearbyState({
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: RescueSpace.edge,
      children: controller.wasRead
          ? _state(context, context.texts)
          : [
              LinearProgressIndicator(
                semanticsLabel: context.texts.readinessChecking,
              ),
            ],
    ),
  );

  List<Widget> _state(BuildContext context, RescueLocalizations texts) =>
      switch (controller.reading?.state) {
        null => [
          _band(
            RescueIcons.unknown,
            texts.readinessUnknown,
            texts.readinessNoAnswer,
          ),
        ],
        TransportState.missingService => [
          _band(
            RescueIcons.problem,
            texts.nearbyMissing,
            texts.nearbyMissingNote,
            tone: RescueTone.warning,
          ),
        ],
        TransportState.needsPermission => [
          _band(RescueIcons.network, texts.nearbyAsk, texts.nearbyAskNote),
          FilledButton(
            onPressed: controller.askPermission,
            child: Text(texts.nearbyContinue),
          ),
        ],
        TransportState.permissionBlocked => [
          _band(
            RescueIcons.refused,
            texts.nearbyBlocked,
            texts.nearbyBlockedNote,
            tone: RescueTone.warning,
          ),
          FilledButton(
            onPressed: () => _openOrExplain(context, openPermissions),
            child: Text(texts.openPermissions),
          ),
        ],
        _ when !controller.isOn => [
          _band(RescueIcons.pause, texts.nearbyOff, texts.nearbyOffNote),
          FilledButton(
            onPressed: () => onSearch(true),
            child: Text(texts.nearbyTurnOn),
          ),
        ],
        TransportState.bluetoothOff => [
          _band(
            RescueIcons.bluetoothOff,
            texts.nearbyBluetooth,
            texts.nearbyBluetoothNote,
            tone: RescueTone.warning,
          ),
          FilledButton(
            onPressed: () =>
                _openOrExplain(context, controller.askForBluetooth),
            child: Text(texts.nearbyBluetoothOn),
          ),
        ],
        TransportState.ready => [
          _search(texts),
          if (controller.phones.isNotEmpty || controller.lastRefusal != null)
            ConnectedPhoneRows(controller),
          OutlinedButton(
            onPressed: () => onSearch(false),
            child: Text(texts.nearbyTurnOff),
          ),
        ],
      };

  Widget _search(RescueLocalizations texts) {
    final waiting = controller.waiting;
    return switch ((controller.connected, controller.problem)) {
      (final connected?, _) when connected > 0 => _band(
        RescueIcons.otherPhones,
        texts.nearbyConnected(connected),
        [
          texts.nearbyConnectedNote,
          if (waiting > 0) texts.nearbyWaiting(waiting),
        ].join(' '),
        tone: RescueTone.safe,
      ),
      (_?, _) => _band(
        RescueIcons.network,
        texts.nearbyLooking,
        waiting > 0 ? texts.nearbyWaiting(waiting) : texts.nearbyLookingNote,
      ),
      (null, final problem?) => _band(
        RescueIcons.problem,
        texts.nearbyFailed,
        [
          texts.nearbyFailedNote(problem),
          // Up to Android 12 nothing is found while it is off.
          if (controller.reading?.asksForLocation ?? false)
            texts.nearbyFailedLocation,
        ].join(' '),
        tone: RescueTone.warning,
      ),
      (null, null) => LinearProgressIndicator(
        semanticsLabel: texts.nearbyStarting,
      ),
    };
  }

  Widget _band(
    IconData icon,
    String title,
    String body, {
    RescueTone tone = RescueTone.info,
  }) =>
      InfoBand(icon: icon, title: title, body: body, tone: tone, isLive: true);

  Future<void> _openOrExplain(
    BuildContext context,
    Future<bool> Function() open,
  ) async {
    final isOpen = await open();
    if (isOpen || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.texts.fixFailed)));
  }
}

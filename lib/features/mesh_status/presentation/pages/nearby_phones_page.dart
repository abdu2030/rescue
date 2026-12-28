import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';

/// Says what this phone needs to reach phones nearby, and why, before Android
/// asks. Nothing else in the app waits for the answer.
class NearbyPhonesPage extends StatefulWidget {
  const NearbyPhonesPage({
    super.key,
    required this.transport,
    required this.openPermissions,
  });

  final MeshTransport transport;

  /// Returns false when the settings of the app did not open.
  final Future<bool> Function() openPermissions;

  @override
  State<NearbyPhonesPage> createState() => _NearbyPhonesPageState();
}

class _NearbyPhonesPageState extends State<NearbyPhonesPage> {
  late final AppLifecycleListener _lifecycle;
  TransportReading? _reading;
  RadioCheck? _test;
  bool _wasRead = false;
  bool _isTesting = false;

  /// While Android shows its question.
  bool _isAsking = false;

  @override
  void initState() {
    super.initState();
    // The person may come back from the settings.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_read()));
    unawaited(_read());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return RescueDetailPage(
      title: texts.nearbyPhones,
      children: _wasRead
          ? [
              ..._state(texts),
              const SizedBox(height: RescueSpace.edge),
              SignRows(children: _facts(texts)),
            ]
          : [LinearProgressIndicator(semanticsLabel: texts.readinessChecking)],
    );
  }

  List<Widget> _state(RescueLocalizations texts) => switch (_reading?.state) {
    null => [
      InfoBand(
        icon: RescueIcons.unknown,
        title: texts.readinessUnknown,
        body: texts.readinessNoAnswer,
        tone: RescueTone.info,
        isLive: true,
      ),
    ],
    TransportState.missingService => [
      InfoBand(
        icon: RescueIcons.problem,
        title: texts.nearbyMissing,
        body: texts.nearbyMissingNote,
        tone: RescueTone.warning,
        isLive: true,
      ),
    ],
    TransportState.needsPermission => [
      InfoBand(
        icon: RescueIcons.network,
        title: texts.nearbyAsk,
        body: texts.nearbyAskNote,
        tone: RescueTone.info,
        isLive: true,
      ),
      _button(texts.nearbyContinue, _askPermission),
    ],
    TransportState.permissionBlocked => [
      InfoBand(
        icon: RescueIcons.refused,
        title: texts.nearbyBlocked,
        body: texts.nearbyBlockedNote,
        tone: RescueTone.warning,
        isLive: true,
      ),
      _button(
        texts.openPermissions,
        () => _openOrExplain(widget.openPermissions),
      ),
    ],
    TransportState.bluetoothOff => [
      InfoBand(
        icon: RescueIcons.bluetoothOff,
        title: texts.nearbyBluetooth,
        body: texts.nearbyBluetoothNote,
        tone: RescueTone.warning,
        isLive: true,
      ),
      _button(
        texts.nearbyBluetoothOn,
        () => _openOrExplain(widget.transport.askForBluetooth),
      ),
    ],
    TransportState.ready => [
      _ready(texts),
      if (_isTesting) ...[
        const SizedBox(height: RescueSpace.edge),
        LinearProgressIndicator(semanticsLabel: texts.nearbyTesting),
      ] else
        _button(texts.nearbyTest, _runTest),
    ],
  };

  Widget _ready(RescueLocalizations texts) => switch (_test) {
    null => InfoBand(
      icon: RescueIcons.done,
      title: texts.nearbyAllowed,
      body: texts.nearbyAllowedNote,
      tone: RescueTone.safe,
      isLive: true,
    ),
    RadioCheck(problem: null) => InfoBand(
      icon: RescueIcons.done,
      title: texts.nearbyTestWorked,
      body: texts.nearbyTestWorkedNote,
      tone: RescueTone.safe,
      isLive: true,
    ),
    RadioCheck(:final problem?) => InfoBand(
      icon: RescueIcons.problem,
      title: texts.nearbyTestFailed,
      body: texts.nearbyTestFailedNote(problem),
      tone: RescueTone.warning,
      isLive: true,
    ),
  };

  Widget _button(String label, VoidCallback onPressed) => Padding(
    padding: const EdgeInsets.only(top: RescueSpace.edge),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(onPressed: onPressed, child: Text(label)),
    ),
  );

  List<Widget> _facts(RescueLocalizations texts) {
    final state = _reading?.state;
    final asksForLocation =
        (_reading?.asksForLocation ?? false) &&
        (state == TransportState.needsPermission ||
            state == TransportState.permissionBlocked);
    return [
      SignRow(
        icon: RescueIcons.savedHere,
        title: texts.nearbyWithout,
        details: [texts.nearbyWithoutNote],
      ),
      if (asksForLocation)
        SignRow(
          icon: RescueIcons.noPosition,
          title: texts.nearbyLocation,
          details: [texts.nearbyLocationNote],
        ),
      SignRow(
        icon: RescueIcons.phone,
        title: texts.nearbyStays,
        details: [texts.nearbyStaysNote],
      ),
      if (state != TransportState.missingService)
        SignRow(
          icon: RescueIcons.privacy,
          title: texts.nearbyGoogle,
          details: [texts.nearbyGoogleNote],
        ),
    ];
  }

  Future<void> _read() async => _show(await widget.transport.read());

  Future<void> _askPermission() async {
    if (_isAsking) return;
    _isAsking = true;
    final reading = await widget.transport.askPermission();
    _isAsking = false;
    _show(reading);
  }

  void _show(TransportReading? reading) {
    if (!mounted) return;
    // Only the answer to a question tells that Android does not ask any more.
    final staysBlocked =
        _reading?.state == TransportState.permissionBlocked &&
        reading?.state == TransportState.needsPermission;
    setState(() {
      _wasRead = true;
      if (!staysBlocked) _reading = reading;
      if (reading?.state != TransportState.ready) _test = null;
    });
  }

  Future<void> _runTest() async {
    setState(() => _isTesting = true);
    final test = await widget.transport.checkRadio();
    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _test = test;
    });
    // Bluetooth may have been switched off meanwhile.
    await _read();
  }

  Future<void> _openOrExplain(Future<bool> Function() open) async {
    final isOpen = await open();
    if (isOpen || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.texts.fixFailed)));
  }
}

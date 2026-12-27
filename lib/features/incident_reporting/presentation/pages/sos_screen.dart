import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/saved_incident.dart';
import '../../domain/incident_reporting_services.dart';
import '../controllers/sos_controller.dart';
import '../widgets/saved_incident_summary.dart';

/// Saves an SOS as soon as it opens, then shows what happened to it.
class SosScreen extends StatefulWidget {
  const SosScreen({super.key, required this.openServices});

  /// Opens the storage shared by the whole app.
  final Future<IncidentReportingServices> Function() openServices;

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  late final SosController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SosController(
      openServices: widget.openServices,
      languageCode:
          WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    )..addListener(() => setState(() {}));
    unawaited(_controller.save());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final incident = _controller.incident;
    return Scaffold(
      appBar: RescueAppBar('SOS'),
      body: RescuePageScaffold(
        children: [
          Semantics(
            liveRegion: true,
            child: ScreenHeading(switch (_controller.stage) {
              SosStage.saving => 'Saving your SOS',
              SosStage.notSaved => 'SOS not saved',
              SosStage.waiting || SosStage.ready => 'SOS saved on this phone',
              SosStage.cancelled => 'SOS cancelled',
            }),
          ),
          const SizedBox(height: 16),
          ...switch (_controller.stage) {
            SosStage.saving => const [LinearProgressIndicator()],
            SosStage.notSaved => const [
              InfoBand(
                icon: RescueIcons.warning,
                title: 'Nothing was stored',
                body:
                    'Call an official emergency number if you can, or try again.',
                tone: RescueTone.critical,
              ),
            ],
            SosStage.waiting ||
            SosStage.ready => incident == null ? const [] : _saved(incident),
            SosStage.cancelled => [
              Text(switch (_controller.cancellation) {
                SosCancellation.signed =>
                  'Another phone may already have it. A signed cancellation is saved on this phone and will follow it.',
                _ => 'It was removed from this phone. No other phone has it.',
              }),
            ],
          },
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: _actions(),
          ),
        ),
      ),
    );
  }

  List<Widget> _saved(SavedIncident incident) => [
    if (_controller.cancelFailed) ...[
      const InfoBand(
        icon: RescueIcons.warning,
        title: 'The SOS was not cancelled',
        body: 'It is still saved on this phone. Try again.',
        tone: RescueTone.critical,
      ),
      const SizedBox(height: 16),
    ],
    SavedIncidentSummary(incident: incident),
    const ReviewRow('Urgency', 'Life-threatening', RescueIcons.urgent),
    const ReviewRow(
      'Place',
      'Not included. This version cannot read the position of the phone.',
      RescueIcons.place,
    ),
    if (incident.batteryPercent case final percent?)
      ReviewRow('Battery', '$percent %', RescueIcons.battery),
    const ReviewRow('Sender', 'Unverified sender', RescueIcons.identity),
  ];

  List<Widget> _actions() {
    final isChanging = _controller.isChanging;
    final cancel = OutlinedButton.icon(
      onPressed: isChanging ? null : _controller.cancel,
      icon: const Icon(RescueIcons.close),
      label: const Text('Cancel SOS'),
    );
    final home = FilledButton.icon(
      onPressed: () => Navigator.pop(context),
      icon: const Icon(RescueIcons.confirm),
      label: const Text('Return home'),
    );
    return switch (_controller.stage) {
      SosStage.saving => const [],
      SosStage.notSaved => [
        FilledButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.retry),
          label: const Text('Try again'),
        ),
      ],
      SosStage.waiting => [
        Text(
          'You have ${_controller.secondsLeft} seconds to cancel before it may leave this phone.',
        ),
        cancel,
        FilledButton.icon(
          onPressed: isChanging ? null : _controller.passOnNow,
          icon: const Icon(RescueIcons.skipWait),
          label: const Text('Do not wait'),
        ),
      ],
      SosStage.ready => [cancel, home],
      SosStage.cancelled => [
        OutlinedButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.sos),
          label: const Text('Save a new SOS'),
        ),
        home,
      ],
    };
  }
}

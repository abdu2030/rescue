import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/screen_heading.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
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
    final texts = context.texts;
    final incident = _controller.incident;
    return Scaffold(
      appBar: RescueAppBar(texts.sosTitle),
      body: RescuePageScaffold(
        children: [
          Semantics(
            liveRegion: true,
            child: ScreenHeading(switch (_controller.stage) {
              SosStage.saving => texts.sosSaving,
              SosStage.notSaved => texts.sosNotSaved,
              SosStage.waiting || SosStage.ready => texts.sosSaved,
              SosStage.cancelled => texts.sosCancelled,
            }),
          ),
          const SizedBox(height: 16),
          ...switch (_controller.stage) {
            SosStage.saving => const [LinearProgressIndicator()],
            SosStage.notSaved => [
              InfoBand(
                icon: RescueIcons.warning,
                title: texts.sosNothingStored,
                body: texts.sosNothingStoredNote,
                tone: RescueTone.critical,
              ),
            ],
            SosStage.waiting ||
            SosStage.ready => incident == null ? const [] : _saved(incident),
            SosStage.cancelled => [
              Text(switch (_controller.cancellation) {
                SosCancellation.signed => texts.sosCancellationFollows,
                _ => texts.sosRemoved,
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
      InfoBand(
        icon: RescueIcons.warning,
        title: context.texts.sosCancelFailed,
        body: context.texts.sosCancelFailedNote,
        tone: RescueTone.critical,
      ),
      const SizedBox(height: 16),
    ],
    SavedIncidentSummary(incident: incident),
    ReviewRow(
      context.texts.reviewUrgency,
      context.texts.urgencyLifeThreatening,
      RescueIcons.urgent,
    ),
    ReviewRow(context.texts.place, context.texts.sosNoPlace, RescueIcons.place),
    if (incident.batteryPercent case final percent?)
      ReviewRow(
        context.texts.sosBattery,
        context.texts.percent(percent),
        RescueIcons.battery,
      ),
    ReviewRow(
      context.texts.sosSender,
      context.texts.sosUnverified,
      RescueIcons.identity,
    ),
  ];

  List<Widget> _actions() {
    final texts = context.texts;
    final isChanging = _controller.isChanging;
    final cancel = OutlinedButton.icon(
      onPressed: isChanging ? null : _controller.cancel,
      icon: const Icon(RescueIcons.close),
      label: Text(texts.sosCancel),
    );
    final home = FilledButton.icon(
      onPressed: () => Navigator.pop(context),
      icon: const Icon(RescueIcons.confirm),
      label: Text(texts.returnHome),
    );
    return switch (_controller.stage) {
      SosStage.saving => const [],
      SosStage.notSaved => [
        FilledButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.retry),
          label: Text(texts.tryAgain),
        ),
      ],
      SosStage.waiting => [
        Text(texts.sosSecondsLeft(_controller.secondsLeft)),
        cancel,
        FilledButton.icon(
          onPressed: isChanging ? null : _controller.passOnNow,
          icon: const Icon(RescueIcons.skipWait),
          label: Text(texts.sosDoNotWait),
        ),
      ],
      SosStage.ready => [cancel, home],
      SosStage.cancelled => [
        OutlinedButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.sos),
          label: Text(texts.sosSaveNew),
        ),
        home,
      ],
    };
  }
}

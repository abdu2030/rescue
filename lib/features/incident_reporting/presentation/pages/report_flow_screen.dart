import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/action_bar.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../domain/incident_reporting_services.dart';
import '../controllers/evidence_controller.dart';
import '../controllers/incident_report_controller.dart';
import '../widgets/details_step.dart';
import '../widgets/emergency_type_step.dart';
import '../widgets/evidence_step.dart';
import '../widgets/location_step.dart';
import '../widgets/review_step.dart';
import 'offline_confirmation_screen.dart';

class ReportFlowScreen extends StatefulWidget {
  const ReportFlowScreen({
    super.key,
    required this.openServices,
    required this.sosKey,
    this.type,
  });

  /// Opens the storage and capture services shared by the whole app.
  final Future<IncidentReportingServices> Function() openServices;

  /// An SOS is possible at every step. The report stays as it is.
  final Widget sosKey;

  /// Chosen before the report was opened. An unfinished report keeps its own.
  final IncidentType? type;

  @override
  State<ReportFlowScreen> createState() => _ReportFlowScreenState();
}

class _ReportFlowScreenState extends State<ReportFlowScreen> {
  IncidentReportController? _controller;
  EvidenceController? _evidence;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Phones cut off the microphone in the background, so keep what was
    // recorded up to that point.
    _lifecycle = AppLifecycleListener(
      onPause: () => _evidence?.finishVoiceNote(),
    );
    _openDraft();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _evidence?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final controller = _controller;
    if (controller == null) {
      return Scaffold(
        appBar: RescueAppBar(texts.reportTitle),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final draft = controller.draft;
    final pages = [
      EmergencyTypeStep(
        isUnfinished: controller.isRestored,
        onSelected: controller.selectType,
      ),
      LocationStep(
        placeDescription: draft.placeDescription,
        onPlaceDescription: controller.updatePlaceDescription,
      ),
      DetailsStep(
        description: draft.description,
        urgency: draft.urgency,
        people: draft.peopleAffected,
        injured: draft.hasInjuredOrTrapped,
        needs: draft.hasAccessibilityNeeds,
        hazard: draft.hasImmediateHazard,
        reportedAtLabel: draft.formattedReportedAt,
        visibilityPreference: draft.visibilityPreference,
        onDescription: controller.updateDescription,
        onUrgency: controller.updateUrgency,
        onPeople: controller.updatePeopleAffected,
        onInjured: controller.updateInjured,
        onNeeds: controller.updateAccessibilityNeeds,
        onHazard: controller.updateHazard,
        onRefreshTimestamp: controller.refreshTimestamp,
        onVisibilityPreference: controller.updateVisibilityPreference,
      ),
      EvidenceStep(controller: _evidence),
      ReviewStep(draft: draft, attachments: _evidence?.attachments ?? const []),
    ];
    final isSecuring = _evidence?.activity == EvidenceActivity.securing;
    final canSubmit = !isSecuring && !controller.isSubmitting;

    return Scaffold(
      appBar: RescueAppBar(
        texts.reportTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(texts.reportLeave),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texts.reportStep(controller.step + 1, controller.totalSteps),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (controller.step + 1) / controller.totalSteps,
                ),
              ],
            ),
          ),
          Expanded(
            // With large text, the warning is too high for a small phone.
            child: NestedScrollView(
              headerSliverBuilder: (_, _) => [
                if (controller.isUnsaved)
                  SliverToBoxAdapter(
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: InfoBand(
                          icon: RescueIcons.warning,
                          title: texts.reportUnsaved,
                          body: texts.reportUnsavedNote,
                          tone: RescueTone.critical,
                        ),
                      ),
                    ),
                  ),
              ],
              body: pages[controller.step],
            ),
          ),
          ActionBar(
            sosKey: widget.sosKey,
            child: _buttons(
              back: controller.step == 0
                  ? null
                  : OutlinedButton(
                      onPressed: () => _changeStep(controller.back),
                      child: Text(texts.reportBack),
                    ),
              next: FilledButton(
                onPressed: !controller.isReviewStep
                    ? () => _changeStep(controller.next)
                    : canSubmit
                    ? _saveReport
                    : null,
                child: Text(
                  !controller.isReviewStep
                      ? texts.reportNext
                      : isSecuring
                      ? texts.reportEncrypting
                      : texts.reportSave,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Next to each other, or with large text below each other.
  Widget _buttons({required Widget? back, required Widget next}) {
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.m,
        children: [next, ?back],
      );
    }
    return Row(
      spacing: RescueSpace.m,
      children: [
        if (back != null) Expanded(flex: 2, child: back),
        Expanded(flex: 3, child: next),
      ],
    );
  }

  Future<void> _openDraft() async {
    final services = await widget.openServices();
    if (!mounted) return;

    final controller = IncidentReportController(autosaveStore: services.drafts);
    if (widget.type case final type? when !controller.isRestored) {
      controller.selectType(type);
    }
    controller.addListener(_onChanged);
    final evidenceServices = services.evidence;
    final evidence = evidenceServices == null
        ? null
        : EvidenceController(
            services: evidenceServices,
            draftId: controller.draft.draftId,
            persistDraft: controller.persistDraft,
          );
    evidence?.addListener(_onChanged);
    setState(() {
      _controller = controller;
      _evidence = evidence;
    });
    await evidence?.load();
  }

  void _onChanged() => setState(() {});

  /// A recording must not continue unseen on another step.
  void _changeStep(VoidCallback change) {
    _evidence?.finishVoiceNote();
    change();
  }

  Future<void> _saveReport() async {
    final incident = await _controller!.submit();
    if (!mounted || incident == null) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineConfirmationScreen(
          incident: incident,
          sosKey: widget.sosKey,
        ),
      ),
    );
  }
}

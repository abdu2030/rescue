import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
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
  const ReportFlowScreen({super.key, required this.openServices});

  /// Opens the storage and capture services shared by the whole app.
  final Future<IncidentReportingServices> Function() openServices;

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
    final controller = _controller;
    if (controller == null) {
      return Scaffold(
        appBar: RescueAppBar('Emergency report'),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final draft = controller.draft;
    final pages = [
      EmergencyTypeStep(onSelected: controller.selectType),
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
        'Emergency report',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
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
                Text('Step ${controller.step + 1} of ${controller.totalSteps}'),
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
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: InfoBand(
                          icon: RescueIcons.warning,
                          title: 'Not saved on this phone',
                          body:
                              'The report could not be stored securely. Keep the app open, and call official emergency numbers if you can.',
                          tone: RescueTone.critical,
                        ),
                      ),
                    ),
                  ),
              ],
              body: pages[controller.step],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _buttons(
                back: controller.step == 0
                    ? null
                    : OutlinedButton(
                        onPressed: () => _changeStep(controller.back),
                        child: const Text('Back'),
                      ),
                next: FilledButton(
                  onPressed: !controller.isReviewStep
                      ? () => _changeStep(controller.next)
                      : canSubmit
                      ? _saveReport
                      : null,
                  child: Text(
                    !controller.isReviewStep
                        ? 'Continue'
                        : isSecuring
                        ? 'Encrypting evidence'
                        : 'Save emergency report',
                  ),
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
        if (back != null) Expanded(child: back),
        Expanded(flex: 2, child: next),
      ],
    );
  }

  Future<void> _openDraft() async {
    final services = await widget.openServices();
    if (!mounted) return;

    final controller = IncidentReportController(autosaveStore: services.drafts);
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
        builder: (_) => OfflineConfirmationScreen(incident: incident),
      ),
    );
  }
}

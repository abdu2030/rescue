import 'package:material_ui/material_ui.dart';

import '../controllers/file_incident_draft_autosave_store.dart';
import '../controllers/incident_report_controller.dart';
import '../widgets/details_step.dart';
import '../widgets/emergency_type_step.dart';
import '../widgets/evidence_step.dart';
import '../widgets/location_step.dart';
import '../widgets/review_step.dart';
import 'offline_confirmation_screen.dart';

class ReportFlowScreen extends StatefulWidget {
  const ReportFlowScreen({super.key, IncidentReportController? controller})
    : _controller = controller;

  final IncidentReportController? _controller;

  @override
  State<ReportFlowScreen> createState() => _ReportFlowScreenState();
}

class _ReportFlowScreenState extends State<ReportFlowScreen> {
  IncidentReportController? controller;
  bool _isLoadingDraft = true;

  @override
  void initState() {
    super.initState();
    final injectedController = widget._controller;
    if (injectedController != null) {
      controller = injectedController;
      controller!.addListener(_onControllerChanged);
      _isLoadingDraft = false;
      return;
    }

    _loadAutosavedDraft();
  }

  @override
  void dispose() {
    controller?.removeListener(_onControllerChanged);
    if (widget._controller == null) controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (_isLoadingDraft || controller == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Emergency report')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final draft = controller.draft;
    final pages = [
      EmergencyTypeStep(onSelected: controller.selectType),
      LocationStep(
        selected: draft.locationMode,
        source: draft.locationSource,
        accuracyMeters: draft.locationAccuracyMeters,
        onChanged: controller.updateLocationMode,
        onSourceChanged: controller.updateLocationSource,
        onAccuracyChanged: controller.updateLocationAccuracy,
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
      EvidenceStep(
        voice: draft.hasVoiceNote,
        photo: draft.hasPhoto,
        video: draft.hasVideo,
        onVoice: controller.updateVoiceNote,
        onPhoto: controller.updatePhoto,
        onVideo: controller.updateVideo,
      ),
      ReviewStep(draft: draft),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency report'),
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
          Expanded(child: pages[controller.step]),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (controller.step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: controller.back,
                        child: const Text('Back'),
                      ),
                    ),
                  if (controller.step > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: controller.isReviewStep
                          ? _showOfflineConfirmation
                          : controller.next,
                      child: Text(
                        controller.isReviewStep
                            ? 'Save and send emergency report'
                            : 'Continue',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAutosavedDraft() async {
    IncidentDraftAutosaveStore autosaveStore;
    try {
      autosaveStore = await FileIncidentDraftAutosaveStore.open();
    } on Object {
      autosaveStore = MemoryIncidentDraftAutosaveStore();
    }
    if (!mounted) return;

    final loadedController = IncidentReportController(
      autosaveStore: autosaveStore,
    );
    loadedController.addListener(_onControllerChanged);
    setState(() {
      controller = loadedController;
      _isLoadingDraft = false;
    });
  }

  void _onControllerChanged() => setState(() {});

  void _showOfflineConfirmation() {
    controller?.clearAutosavedDraft();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const OfflineConfirmationScreen()),
    );
  }
}

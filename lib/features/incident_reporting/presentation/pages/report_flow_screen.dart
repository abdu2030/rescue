import 'package:flutter/material.dart';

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
  late final IncidentReportController controller;

  @override
  void initState() {
    super.initState();
    controller = widget._controller ?? IncidentReportController();
    controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    if (widget._controller == null) controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = controller.draft;
    final pages = [
      EmergencyTypeStep(onSelected: controller.selectType),
      LocationStep(
        selected: draft.locationMode,
        onChanged: controller.updateLocationMode,
      ),
      DetailsStep(
        urgency: draft.urgency,
        people: draft.peopleAffected,
        injured: draft.hasInjuredOrTrapped,
        needs: draft.hasAccessibilityNeeds,
        hazard: draft.hasImmediateHazard,
        onUrgency: controller.updateUrgency,
        onPeople: controller.updatePeopleAffected,
        onInjured: controller.updateInjured,
        onNeeds: controller.updateAccessibilityNeeds,
        onHazard: controller.updateHazard,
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

  void _onControllerChanged() => setState(() {});

  void _showOfflineConfirmation() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const OfflineConfirmationScreen()),
    );
  }
}

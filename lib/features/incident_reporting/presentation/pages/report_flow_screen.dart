import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../design_system/components/age_builder.dart';
import '../../../../design_system/components/rescue_app_bar.dart';
import '../../../../design_system/components/touch_pause.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/incident_reporting_services.dart';
import '../controllers/evidence_controller.dart';
import '../controllers/incident_report_controller.dart';
import '../follow_incident.dart';
import '../report_questions.dart';
import '../widgets/kind_step.dart';
import '../widgets/report_frame.dart';
import '../widgets/review_step.dart';
import '../widgets/text_steps.dart';
import 'offline_confirmation_screen.dart';
import 'report_question_page.dart';

/// A new report: what happens, where it is, and save. Everything else is a
/// question of its own that can be left open.
class ReportFlowScreen extends StatefulWidget {
  const ReportFlowScreen({
    super.key,
    required this.openServices,
    required this.follow,
    required this.position,
    required this.sosKey,
    this.draftId,
    this.type,
    this.clock = DateTime.now,
  });

  /// Opens the storage and capture services shared by the whole app.
  final Future<IncidentReportingServices> Function() openServices;

  /// Tells what is proven about the report once it is saved.
  final FollowIncident follow;
  final PositionTools position;

  /// An SOS is possible at every step. The report stays as it is.
  final Widget sosKey;

  /// The unfinished report to continue. Null begins a new one.
  final String? draftId;

  /// Chosen before the new report was opened.
  final IncidentType? type;
  final DateTime Function() clock;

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
    return PopScope(
      canPop: !controller.canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.back();
      },
      child: ReportFrame(
        controller: controller,
        sosKey: widget.sosKey,
        actions: [
          AppBarAction(
            texts.reportLeave,
            onPressed: () {
              controller.finishLater();
              // Past the step before, which going back would show.
              Navigator.of(context).pop();
            },
          ),
        ],
        body: switch (controller.step) {
          ReportStep.kind => KindStep(
            type: draft.type,
            onSelected: controller.selectType,
          ),
          ReportStep.place => PlaceStep(
            controller: controller,
            tools: widget.position,
          ),
          ReportStep.review => AgeBuilder(
            builder: (_) => ReviewStep(
              draft: draft,
              attachments: _evidence?.attachments ?? const [],
              isUnfinished: controller.isRestored,
              isFindingPosition: controller.search.isRunning,
              now: widget.clock(),
              onQuestion: _ask,
              onVisibility: _askWhoMayRead,
              onTimeNow: controller.refreshTimestamp,
            ),
          ),
        },
        bottom: switch (controller.step) {
          ReportStep.kind => Text(texts.typeNext),
          ReportStep.place => _button(
            draft.place.isUnsaid && !controller.search.isRunning
                ? texts.placeDoNotKnow
                : texts.reportNext,
            controller.finishPlace,
          ),
          ReportStep.review =>
            _evidence?.activity == EvidenceActivity.securing
                ? _button(texts.reportEncrypting, null)
                : _button(
                    texts.reportSave,
                    controller.isSubmitting ? null : _saveReport,
                  ),
        },
      ),
    );
  }

  /// The second of two quick taps on "I do not know where" must not save.
  Widget _button(String label, VoidCallback? onPressed) => TouchPause(
    key: ValueKey(_controller!.step),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(onPressed: onPressed, child: Text(label)),
    ),
  );

  Future<void> _openDraft() async {
    final services = await widget.openServices();
    if (!mounted) return;

    final controller = IncidentReportController(
      autosaveStore: services.drafts,
      positions: widget.position.finder,
      draftId: widget.draftId,
      type: widget.type,
      clock: widget.clock,
    )..addListener(_onChanged);
    final evidenceServices = services.evidence;
    final evidence = evidenceServices == null
        ? null
        : EvidenceController(
            services: evidenceServices,
            draftId: controller.draft.draftId,
            interruptedDraftId: services.drafts.interruptedDraftId,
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

  Future<void> _ask(ReportQuestion question) async {
    await _open(
      ReportQuestionPage(
        question: question,
        controller: _controller!,
        evidence: _evidence,
        position: widget.position,
        sosKey: widget.sosKey,
      ),
    );
    // A recording must not continue unseen.
    await _evidence?.finishVoiceNote();
  }

  void _askWhoMayRead() => _open(
    ReportVisibilityPage(controller: _controller!, sosKey: widget.sosKey),
  );

  Future<void> _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _saveReport() async {
    final incident = await _controller!.submit();
    if (!mounted || incident == null) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineConfirmationScreen(
          incident: incident,
          follow: widget.follow,
          sosKey: widget.sosKey,
        ),
      ),
    );
  }
}

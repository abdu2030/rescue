import 'package:material_ui/material_ui.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';
import '../../../../design_system/components/form_tiles.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/report_code.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/status_strip.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../domain/entities/tracked_incident.dart';
import '../controllers/reports_controller.dart';
import '../delivery_texts.dart';
import '../widgets/delivery_status_timeline.dart';
import '../widgets/failure_dialog.dart';
import 'correction_page.dart';

/// One SOS or report: what is proven, what it says, and how to change it.
class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.controller,
    required this.incidentId,
    required this.clock,
  });

  final ReportsController controller;
  final String incidentId;
  final DateTime Function() clock;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  bool _isCancelling = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final incident = widget.controller.incident(widget.incidentId);
        return RescueDetailPage(
          title: incident == null ? 'Report' : incidentTitle(incident),
          children: incident == null
              ? const [Text('This report is not on this phone any more.')]
              : _content(incident, widget.clock()),
        );
      },
    );
  }

  List<Widget> _content(TrackedIncident incident, DateTime now) {
    final state = incident.stateAt(now);
    return [
      Semantics(
        liveRegion: true,
        child: InfoBand(
          icon: stateIcon(state),
          title: currentStateText(incident, now),
          body: _note(incident, state, now),
          tone: stateTone(state),
        ),
      ),
      const SizedBox(height: 16),
      ReportCode(
        incident.shortCode,
        label: 'Report code',
        hint: 'Say this code to help others find your report.',
      ),
      const SizedBox(height: 16),
      if (incident.isExercise)
        const StatusStrip(
          icon: RescueIcons.practice,
          label: 'Practice version',
          message: 'This is marked as an exercise, not as a real emergency.',
          tone: RescueTone.exercise,
        ),
      const SectionTitle('What happened to it'),
      DeliveryStatusTimeline(incident: incident, now: now),
      const SizedBox(height: 8),
      const SectionTitle('What it says'),
      ..._details(incident),
      if (incident.canBeChanged(now)) ...[
        const SizedBox(height: 24),
        ..._actions(incident),
      ],
    ];
  }

  String _note(TrackedIncident incident, ReceiptState state, DateTime now) {
    if (state == ReceiptState.cancelled) {
      final cancellation = incident.cancellation!;
      return switch (cancellation.stateAt(now)) {
        ReceiptState.queued =>
          'A signed cancellation is saved on this phone. It has not been passed on yet, so other phones may still show the report.',
        final way =>
          'The cancellation: ${stateText(way, phoneCount: cancellation.carrierCount)}',
      };
    }
    if (state == ReceiptState.rejected) {
      for (final receipt in incident.updates.first.receipts) {
        if (receipt.reason case final reason?) return refusalText(reason);
      }
    }
    return [
      stateNote(state),
      if (incident.isCorrectionBehind(now))
        'Your correction has not come as far yet.',
    ].join(' ');
  }

  List<Widget> _details(TrackedIncident incident) {
    final details = incident.details;
    String yesOrNo(bool value) => value ? 'Yes' : 'No';
    return [
      ReviewRow(
        'Place',
        details.place.isEmpty ? 'Not known' : details.place,
        RescueIcons.place,
      ),
      if (details.description.isNotEmpty || !incident.isSos)
        ReviewRow(
          'What happened',
          details.description.isEmpty ? 'Not described' : details.description,
          RescueIcons.text,
        ),
      if (details.peopleAffected case final people?)
        ReviewRow('People affected', '$people', RescueIcons.people),
      if (details.hasInjuredOrTrapped case final value?)
        ReviewRow(
          'Someone is injured or trapped',
          yesOrNo(value),
          RescueIcons.injured,
        ),
      if (details.hasAccessibilityNeeds case final value?)
        ReviewRow(
          'Accessibility or medical needs',
          yesOrNo(value),
          RescueIcons.accessibility,
        ),
      if (details.hasImmediateHazard case final value?)
        ReviewRow(
          'Immediate hazard nearby',
          yesOrNo(value),
          RescueIcons.hazard,
        ),
    ];
  }

  List<Widget> _actions(TrackedIncident incident) {
    final name = incident.isSos ? 'SOS' : 'report';
    return [
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _isCancelling ? null : () => _correct(incident),
          icon: const Icon(RescueIcons.edit),
          label: Text('Correct this $name'),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _isCancelling ? null : () => _cancel(incident),
          icon: const Icon(RescueIcons.close),
          label: Text('Cancel this $name'),
        ),
      ),
    ];
  }

  void _correct(TrackedIncident incident) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CorrectionPage(
          incident: incident,
          onSave: (corrected) => widget.controller.correct(incident, corrected),
        ),
      ),
    );
  }

  Future<void> _cancel(TrackedIncident incident) async {
    setState(() => _isCancelling = true);
    var isRemoved = false;
    var hasFailed = false;
    try {
      isRemoved = await _removeOrCancel(incident);
    } on Object {
      hasFailed = true;
    }
    if (!mounted) return;
    setState(() => _isCancelling = false);
    if (hasFailed) {
      await showFailure(
        context,
        title: 'It was not cancelled',
        message: 'Nothing changed. Try again.',
      );
    } else if (isRemoved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Removed from this phone. No other phone has it.'),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  /// Returns true when the report was deleted from this phone.
  Future<bool> _removeOrCancel(TrackedIncident incident) async {
    if (incident.canBeRemoved) {
      if (await _confirmRemoval(incident) != true) return false;
      if (await widget.controller.remove(incident.incidentId)) return true;
      // It was handed to another phone while the question was open.
      if (!mounted) return false;
    }
    final reason = await _askReason(incident);
    if (reason != null) {
      await widget.controller.cancel(incident.incidentId, reason);
    }
    return false;
  }

  Future<bool?> _confirmRemoval(TrackedIncident incident) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete this ${incident.isSos ? 'SOS' : 'report'}?'),
      content: Text(
        incident.isSos
            ? 'Only this phone has it. It cannot be restored.'
            : 'Only this phone has it. The report and its photos and recordings cannot be restored.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep it'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  Future<CancellationReason?> _askReason(
    TrackedIncident incident,
  ) => showDialog<CancellationReason>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Why do you cancel it?'),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'Another phone may already have it. A signed cancellation follows it. This cannot be undone.',
          ),
        ),
        for (final reason in CancellationReason.values)
          _DialogOption(
            cancellationText(reason, isSos: incident.isSos),
            onPressed: () => Navigator.pop(context, reason),
          ),
        _DialogOption(
          'Do not cancel it',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

class _DialogOption extends StatelessWidget {
  const _DialogOption(this.label, {required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SimpleDialogOption(
    onPressed: onPressed,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      alignment: AlignmentDirectional.centerStart,
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/sos_band.dart';
import '../../../../design_system/components/status_line.dart';
import '../../../../design_system/components/switch_band.dart';
import '../../../../design_system/components/touch_pause.dart';
import '../../../../design_system/tokens/rescue_colors.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../position/position.dart';
import '../../domain/entities/saved_incident.dart';
import '../../domain/entities/sos_answer.dart';
import '../../domain/incident_reporting_services.dart';
import '../controllers/sos_controller.dart';
import '../follow_incident.dart';
import '../widgets/sos_live_view.dart';
import '../widgets/sos_position.dart';
import '../widgets/sos_question_view.dart';

/// Saves an SOS as soon as it opens. Everything else comes after that.
class SosScreen extends StatefulWidget {
  const SosScreen({
    super.key,
    required this.openServices,
    required this.follow,
    required this.position,
    required this.readPositionChoice,
    required this.callRow,
    required this.isSilent,
    required this.onSilent,
  });

  /// Opens the storage shared by the whole app.
  final Future<IncidentReportingServices> Function() openServices;

  /// Tells what is proven about the SOS once it is saved.
  final FollowIncident follow;
  final PositionTools position;

  /// What the person chose before for every SOS.
  final Future<PositionChoice> Function() readPositionChoice;

  /// The emergency numbers. The app shows the same ones everywhere.
  final Widget callRow;
  final bool isSilent;
  final ValueChanged<bool> onSilent;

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
      positions: widget.position.finder,
      readPositionChoice: widget.readPositionChoice,
    )..addListener(() => setState(() {}));
    unawaited(_controller.save());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A red screen would be seen in a dark hiding place.
  bool get _isRed =>
      !widget.isSilent &&
      switch (_controller.stage) {
        SosStage.cancelled || SosStage.ended => false,
        _ => true,
      };

  @override
  Widget build(BuildContext context) =>
      widget.follow(_controller.incident?.incidentId, _page);

  Widget _page(IncidentWay? way) => Scaffold(
    // Without height. It colours the ground behind the clock of the phone.
    appBar: AppBar(
      toolbarHeight: 0,
      backgroundColor: _isRed ? RescueColors.red : StatusLine.groundOf(context),
      shape: const Border(),
    ),
    body: SafeArea(
      top: false,
      child: CustomScrollView(
        slivers: [
          if (_hasRoomForBand)
            PinnedHeaderSliver(child: _band(way?.proven))
          else
            SliverToBoxAdapter(child: _band(way?.proven)),
          SliverToBoxAdapter(
            child: MovingInk(child: OwnPlaces(child: _belowBand(way?.way))),
          ),
        ],
      ),
    ),
    bottomNavigationBar: _bottom(),
  );

  /// "Cancel SOS" has only 10 seconds, so it stays in view while the questions
  /// move. With large text or an open keyboard it would leave no room for them.
  bool get _hasRoomForBand =>
      MediaQuery.textScalerOf(context).scale(10) <= 13 &&
      MediaQuery.viewInsetsOf(context).bottom == 0 &&
      MediaQuery.sizeOf(context).height >= 560;

  Widget _belowBand(Widget? way) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SwitchBand(
        icon: RescueIcons.silent,
        title: context.texts.silentTitle,
        note: widget.isSilent
            ? context.texts.silentOnNote
            : context.texts.silentOffNote,
        value: widget.isSilent,
        onChanged: widget.onSilent,
      ),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(RescueSpace.edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _content(way),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _band(String? proven) {
    final texts = context.texts;
    final isChanging = _controller.isChanging;
    final (title, note, actions) = switch (_controller.stage) {
      SosStage.saving => (texts.sosSaving, null, const <SosBandAction>[]),
      SosStage.notSaved => (
        texts.sosNotSaved,
        texts.sosNothingStored,
        const <SosBandAction>[],
      ),
      SosStage.waiting => (
        texts.sosSaved,
        texts.sosSecondsLeft(_controller.secondsLeft),
        [
          SosBandAction(
            texts.sosCancel,
            isChanging ? null : _controller.cancel,
          ),
          SosBandAction(
            texts.sosDoNotWait,
            isChanging ? null : _controller.passOnNow,
          ),
        ],
      ),
      SosStage.ready => (
        texts.sosActive,
        proven == null ? texts.sosActiveNote : texts.sosActiveProven(proven),
        [SosBandAction(texts.cancelSafe, isChanging ? null : _askIfSafe)],
      ),
      SosStage.cancelled => (
        texts.sosCancelled,
        switch (_controller.cancellation) {
          SosCancellation.signed => texts.sosCancellationFollows,
          _ => texts.sosRemoved,
        },
        const <SosBandAction>[],
      ),
      SosStage.ended => (
        texts.sosEnded,
        texts.sosEndedNote,
        const <SosBandAction>[],
      ),
    };
    return SosBand(
      mark: (_controller.incident?.isExercise ?? false)
          ? texts.practiceTitle
          : null,
      title: title,
      note: note,
      isActive: _isRed,
      actions: actions,
    );
  }

  List<Widget> _content(Widget? way) {
    final incident = _controller.incident;
    return switch (_controller.stage) {
      SosStage.saving => const [LinearProgressIndicator()],
      SosStage.notSaved => [widget.callRow],
      SosStage.waiting || SosStage.ready => [
        if (_controller.changeFailed) ...[
          _failure(
            context.texts.sosChangeFailed,
            context.texts.sosChangeFailedNote,
          ),
          const SizedBox(height: RescueSpace.edge),
        ],
        if (_controller.answerFailed) ...[
          _failure(
            context.texts.answerNotSaved,
            context.texts.answerNotSavedNote,
          ),
          const SizedBox(height: RescueSpace.s),
          OutlinedButton(
            onPressed: _controller.storeAgain,
            child: Text(context.texts.tryAgain),
          ),
          const SizedBox(height: RescueSpace.edge),
        ],
        _questionOrView(incident!, way),
      ],
      SosStage.cancelled || SosStage.ended => const [],
    };
  }

  Widget _questionOrView(SavedIncident incident, Widget? way) =>
      switch (_controller.question) {
        final question? => _questionAndPosition(question),
        null => SosLiveView(
          incident: incident,
          way: way,
          controller: _controller,
          position: widget.position,
          callRow: widget.callRow,
        ),
      };

  /// The position comes first only when somebody has to do something for it. On a
  /// small phone it would push the answers away.
  Widget _questionAndPosition(SosQuestion question) {
    final needsPerson = _controller.search?.problem?.isForThePerson ?? false;
    final parts = [
      SosQuestionView(
        question: question,
        isFirst: question == SosQuestion.values.first,
        onAnswer: _controller.answer,
      ),
      SosPositionRow(controller: _controller, tools: widget.position),
    ];
    return TouchPause(
      // The answers move when the position comes above them.
      key: ValueKey((question, needsPerson)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.edge,
        children: needsPerson ? [...parts.reversed] : parts,
      ),
    );
  }

  Widget _failure(String title, String note) => InfoBand(
    icon: RescueIcons.warning,
    title: title,
    body: note,
    tone: RescueTone.critical,
    isLive: true,
  );

  Widget? _bottom() {
    final texts = context.texts;
    final close = FilledButton(
      onPressed: () => Navigator.pop(context),
      child: Text(texts.closePage),
    );
    return switch (_controller.stage) {
      SosStage.saving => null,
      SosStage.notSaved => _bar([
        FilledButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.retry),
          label: Text(texts.tryAgain),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(texts.closePage),
        ),
      ]),
      SosStage.waiting || SosStage.ready => switch (_controller.question) {
        final question? => _bar([
          TouchPause(
            key: ValueKey(question),
            child: SosQuestionFooter(
              question: question,
              onSkip: _controller.skip,
            ),
          ),
        ]),
        null => _bar([close]),
      },
      SosStage.cancelled || SosStage.ended => _bar([
        close,
        OutlinedButton.icon(
          onPressed: _controller.save,
          icon: const Icon(RescueIcons.sos),
          label: Text(texts.sosSaveNew),
        ),
      ]),
    };
  }

  Widget _bar(List<Widget> children) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(
          color: Theme.of(context).colorScheme.outline,
          width: RescueRule.part,
        ),
      ),
    ),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(RescueSpace.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: RescueSpace.s,
          children: children,
        ),
      ),
    ),
  );

  Future<void> _askIfSafe() async {
    final texts = context.texts;
    final isMistake = await askToChoose<bool>(
      context,
      title: texts.safeQuestion,
      note: texts.safeQuestionNote,
      choices: {false: texts.safeYes, true: texts.cancelMistake},
      keepLabel: texts.safeKeep,
    );
    if (isMistake == null || !mounted) return;
    await (isMistake ? _controller.cancel() : _controller.end());
  }
}

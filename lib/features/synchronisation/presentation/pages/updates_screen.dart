import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/identifiers/short_code.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../../design_system/components/choice_dialog.dart';
import '../../../../design_system/components/choices.dart';
import '../../../../design_system/components/info_band.dart';
import '../../../../design_system/components/page_scaffold.dart';
import '../../../../design_system/components/section_title.dart';
import '../../../../design_system/components/sign_row.dart';
import '../../../../design_system/tokens/rescue_icons.dart';
import '../../../../design_system/tokens/rescue_space.dart';
import '../../../../design_system/tokens/rescue_tone.dart';
import '../../../../l10n/texts.dart';
import '../../../../l10n/time_text.dart';
import '../../domain/sync_stock.dart';
import '../controllers/updates_controller.dart';
import '../sync_texts.dart';

/// What waits for the organisations of this person, and whether this phone knows
/// the latest. Every problem says what happens next, and what the person can do.
class UpdatesScreen extends StatefulWidget {
  const UpdatesScreen({
    super.key,
    required this.controller,
    required this.usesLittleData,
    required this.onLittleData,
    required this.onIncident,
    required this.describeChange,
  });

  final UpdatesController controller;
  final bool usesLittleData;
  final ValueChanged<bool> onLittleData;

  /// Opens the emergency of a task, by the ids of the organisation and of the
  /// emergency.
  final void Function(String organisationId, String incidentId) onIncident;

  /// What a command about an emergency says, line by line.
  final List<String> Function(BuildContext context, ToldCommand command)
  describeChange;

  @override
  State<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends State<UpdatesScreen> {
  /// 0 is "not now".
  static const _hours = [4, 8, 24, 0];

  UpdatesController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final texts = context.texts;
      return RescueDetailPage(
        title: texts.syncTitle,
        children: _controller.account == null ? const [] : _parts(context),
      );
    },
  );

  List<Widget> _parts(BuildContext context) {
    final texts = context.texts;
    return [
      SyncBand(_controller),
      const SizedBox(height: RescueSpace.l),
      SizedBox(
        width: double.infinity,
        child: _controller.sync.isBusy
            ? OutlinedButton.icon(
                onPressed: _controller.stop,
                icon: const Icon(RescueIcons.stop),
                label: Text(texts.syncStop),
              )
            : FilledButton.icon(
                onPressed: () => unawaited(_controller.updateNow()),
                icon: const Icon(RescueIcons.retry),
                label: Text(texts.syncNow),
              ),
      ),
      if (_controller.assignments case final assignments
          when assignments.isNotEmpty) ...[
        const SizedBox(height: RescueSpace.l),
        SectionTitle(texts.tasksYours),
        SignRows(
          children: [
            for (final assignment in assignments)
              SignRow(
                icon: RescueIcons.task,
                title: assignment.title,
                details: [assignment.place],
                note: texts.taskFrom(
                  _nameOf(assignment.organisationId),
                  timeText(context, assignment.writtenAt, _controller.now),
                ),
                onTap: switch (assignment.incidentId) {
                  null => null,
                  final incidentId => () => widget.onIncident(
                    assignment.organisationId,
                    incidentId,
                  ),
                },
              ),
          ],
        ),
        const SizedBox(height: RescueSpace.s),
        Text(texts.tasksNoAnswer),
      ],
      const SizedBox(height: RescueSpace.l),
      if (_controller.wasNotKept || _controller.hasLeft) ...[
        InfoBand(
          icon: RescueIcons.problem,
          tone: RescueTone.warning,
          title: _controller.hasLeft ? texts.commandHasLeft : texts.syncStorage,
          body: _controller.hasLeft
              ? texts.commandHasLeftNote
              : texts.syncStorageNote,
          isLive: true,
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      if (_controller.openChanges case final changes
          when changes.isNotEmpty) ...[
        SectionTitle(texts.changesOpen),
        SignRows(
          children: [for (final change in changes) _change(context, change)],
        ),
        const SizedBox(height: RescueSpace.l),
      ],
      SectionTitle(texts.availabilityTitle),
      if (_controller.organisations.isNotEmpty && !_controller.mayTell)
        InfoBand(
          icon: RescueIcons.expired,
          tone: RescueTone.warning,
          title: texts.offlineExpired,
          body: texts.offlineExpiredNote,
        )
      else
        SignRows(
          children: [
            for (final organisation in _controller.organisations)
              _organisation(context, organisation),
            if (_controller.organisations.isEmpty)
              SignRow(
                icon: RescueIcons.people,
                title: texts.accountNoOrganisation,
                details: [texts.accountNoOrganisationNote],
              ),
          ],
        ),
      const SizedBox(height: RescueSpace.l),
      SectionTitle(texts.syncData),
      Choices(columns: 2, [
        for (final (isLittle, label) in [
          (false, texts.syncDataUsual),
          (true, texts.syncDataLittle),
        ])
          Choice(
            label,
            isSelected: isLittle == widget.usesLittleData,
            onTap: () => widget.onLittleData(isLittle),
          ),
      ]),
      const SizedBox(height: RescueSpace.s),
      Text(texts.syncDataNote),
    ];
  }

  String _nameOf(String organisationId) => _controller.organisations
      .firstWhere((grant) => grant.organisationId == organisationId)
      .organisationName;

  Widget _change(BuildContext context, ToldCommand change) {
    final texts = context.texts;
    final words = commandWords(context, change, _controller.now);
    return SignRow(
      icon: RescueIcons.emergency,
      title: texts.incidentName,
      code: shortCodeFor('${change.payload['incidentId']}'),
      details: widget.describeChange(context, change),
      state: words.state,
      note: words.note,
      action: _canTakeBack(change) ? _takeBackButton([change]) : null,
    );
  }

  static bool _canTakeBack(ToldCommand command) =>
      command.state == CommandState.queued && !command.hasLeft;

  Widget _takeBackButton(List<ToldCommand> commands) => OutlinedButton(
    onPressed: () => unawaited(_controller.takeBack(commands)),
    child: Text(context.texts.commandTakeBack),
  );

  Widget _organisation(
    BuildContext context,
    OrganisationRoleGrant organisation,
  ) {
    final texts = context.texts;
    final now = _controller.now;
    final told = _controller.toldTo(organisation);
    // With several areas, the one that came least far counts.
    final shown = told.isEmpty
        ? null
        : told.reduce((a, b) => isBehind(a, b, now) ? a : b);
    final words = shown == null ? null : commandWords(context, shown, now);
    final onlyHere = told.where(_canTakeBack).toList();
    return SignRow(
      icon: RescueIcons.hand,
      title: organisation.organisationName,
      details: [availabilityText(context, shown, now)],
      state: words?.state,
      note: words?.note,
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: RescueSpace.s,
        children: [
          OutlinedButton(
            onPressed: () => _ask(organisation),
            child: Text(texts.availabilityChange),
          ),
          if (onlyHere.isNotEmpty) _takeBackButton(onlyHere),
        ],
      ),
    );
  }

  Future<void> _ask(OrganisationRoleGrant organisation) async {
    final texts = context.texts;
    final hours = await askToChoose<int>(
      context,
      title: texts.availabilityAsk(organisation.organisationName),
      note: texts.availabilityAskNote,
      choices: {
        for (final hours in _hours)
          hours: hours == 0
              ? texts.availabilityNotNow
              : texts.availabilityHours(hours),
      },
      keepLabel: texts.availabilityKeep,
    );
    if (hours == null) return;
    await _controller.tell(organisation, lasts: Duration(hours: hours));
  }
}

/// Whether the phone is up to date, and if not, why.
class SyncBand extends StatelessWidget {
  const SyncBand(this.controller, {super.key});

  final UpdatesController controller;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final sync = controller.sync;
    final now = controller.now;
    if (sync.isBusy) {
      return InfoBand(
        icon: RescueIcons.register,
        tone: RescueTone.info,
        title: texts.syncBusy,
        body: texts.syncBusyNote,
      );
    }
    if (sync.problem case final problem?) {
      final (title, body) = syncProblemWords(
        texts,
        problem,
        again: clockText(context, sync.nextTryAt ?? now, now),
      );
      return InfoBand(
        icon: RescueIcons.syncProblem,
        tone: RescueTone.warning,
        title: title,
        body: body,
        isLive: true,
      );
    }
    final (icon, tone, title, body) = switch (controller.fetchedAt) {
      _ when controller.hasWaiting => (
        RescueIcons.time,
        RescueTone.info,
        texts.syncWaiting,
        texts.syncWaitingNote,
      ),
      _ when controller.hasMore => (
        RescueIcons.download,
        RescueTone.info,
        texts.syncMore,
        texts.syncMoreNote,
      ),
      null => (
        RescueIcons.unknown,
        RescueTone.info,
        texts.syncNever,
        texts.syncNeverNote,
      ),
      final time => (
        RescueIcons.done,
        RescueTone.safe,
        texts.syncDone,
        texts.syncDoneNote(timeText(context, time, now)),
      ),
    };
    return InfoBand(icon: icon, tone: tone, title: title, body: body);
  }
}

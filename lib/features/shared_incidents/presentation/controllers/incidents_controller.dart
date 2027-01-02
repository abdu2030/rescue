import 'package:flutter/foundation.dart';

import '../../../../core/security/offline_authorisation.dart';
import '../../../account/domain/account_keeper.dart';
import '../../../assignments/domain/assignment.dart';
import '../../../synchronisation/domain/sync_stock.dart';
import '../../domain/incident_change.dart';
import '../../domain/incident_picture.dart';

/// An emergency of one organisation, as this person may see it now.
class SharedIncident {
  const SharedIncident({
    required this.id,
    required this.organisation,
    required this.picture,
    this.task,
    this.sentPeople = 0,
  });

  final String id;
  final OrganisationRoleGrant organisation;
  final IncidentPicture picture;

  /// What the person was asked to do about it.
  final Assignment? task;

  /// How many people were asked to do something about it, as far as this person may
  /// know that.
  final int sentPeople;

  /// Whether this person decides when members say different things.
  bool get mayDecide => organisation.isLeader;
}

/// What the pages show about the emergencies on which somebody works together
/// with others.
class IncidentsController extends ChangeNotifier {
  IncidentsController({
    required AccountKeeper account,
    required Future<SyncStock> Function() openStock,
    DateTime Function() clock = DateTime.now,
  }) : _keeper = account,
       _openStock = openStock,
       _clock = clock;

  final AccountKeeper _keeper;
  final Future<SyncStock> Function() _openStock;
  final DateTime Function() _clock;
  bool _isDisposed = false;

  PhoneAccount? _account;
  List<Assignment> _tasks = const [];
  List<Assignment> _allTasks = const [];
  Map<(String, String), IncidentPicture> _pictures = const {};
  Set<(String, String)> _withRefused = const {};

  DateTime get now => _clock();

  String? get accountId => _account?.authorisation.snapshot.accountId;

  /// False when the time without internet is over. Then nothing is shown.
  bool get maySee => switch (_account?.authorisation.statusAt(now)) {
    OfflineAuthorisationStatus.active ||
    OfflineAuthorisationStatus.grace => true,
    _ => false,
  };

  /// Whether the person decides anywhere.
  bool get leads =>
      _account?.authorisation.snapshot.grants.any((grant) => grant.isLeader) ??
      false;

  /// Those with an open question first, then those with the latest news.
  List<SharedIncident> get incidents {
    final keys = {
      ..._pictures.keys,
      for (final task in _tasks)
        if (task.incidentId case final id?) (task.organisationId, id),
    };
    DateTime newest(SharedIncident incident) =>
        incident.picture.changes.lastOrNull?.writtenAt ??
        incident.task!.writtenAt;
    int open(SharedIncident incident) =>
        incident.picture.openQuestions.isEmpty ? 1 : 0;
    return [for (final (organisation, id) in keys) ?incident(organisation, id)]
      ..sort((a, b) {
        final byOpen = open(a).compareTo(open(b));
        return byOpen != 0 ? byOpen : newest(b).compareTo(newest(a));
      });
  }

  /// Null when this person may not see it, or not any more. Who leads sees what
  /// was said in their areas, and others what they have a task for.
  SharedIncident? incident(String organisationId, String id) {
    final organisation = _account?.authorisation.grantFor(
      organisationId,
      at: now,
    );
    if (organisation == null) return null;
    final task = _tasks
        .where(
          (task) =>
              task.organisationId == organisationId &&
              task.incidentId == id &&
              organisation.covers(task.regionId),
        )
        .firstOrNull;
    final picture = _pictures[(organisationId, id)];
    final isTheirs =
        task != null ||
        organisation.isLeader &&
            picture != null &&
            organisation.covers(_areaOf(picture));
    return isTheirs
        ? SharedIncident(
            id: id,
            organisation: organisation,
            picture: picture ?? IncidentPicture.of(const []),
            task: task,
            sentPeople: {
              for (final it in _allTasks)
                if (it.organisationId == organisationId &&
                    it.incidentId == id &&
                    organisation.covers(it.regionId) &&
                    (organisation.isLeader || it.assigneeId == accountId))
                  it.assigneeId,
            }.length,
          )
        : null;
  }

  static String? _areaOf(IncidentPicture picture) =>
      picture.changes.map((said) => said.regionId).nonNulls.firstOrNull;

  /// The person said something about it that the server did not take.
  bool hasRefused(SharedIncident incident) => _withRefused.contains((
    incident.organisation.organisationId,
    incident.id,
  ));

  /// Reads everything again. It may have changed in the background.
  Future<void> refresh() async {
    try {
      final account = _account = await _keeper.load();
      if (account == null) {
        _tasks = const [];
        _allTasks = const [];
        _pictures = const {};
        _withRefused = const {};
      } else {
        await _read(await _openStock(), accountId!);
      }
    } on Object {
      // The page for checking the phone says that the storage does not open.
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _read(SyncStock stock, String accountId) async {
    final said = <(String, String), List<SaidChange>>{};
    for (final change in await stock.incidentChanges(accountId)) {
      said
          .putIfAbsent((
            change.organisationId,
            change.content.incidentId,
          ), () => [])
          .add(change);
    }
    _pictures = {
      for (final MapEntry(:key, value: changes) in said.entries)
        key: IncidentPicture.of(changes),
    };
    _allTasks = await stock.allAssignments();
    _tasks = [
      for (final task in _allTasks)
        if (task.assigneeId == accountId) task,
    ];
    _withRefused = {
      for (final command in await stock.told(accountId))
        if (command.state == CommandState.refused || command.isTooOld(now))
          if (IncidentChange.read(command.payload) case final change?)
            (command.organisationId, change.incidentId),
    };
  }

  /// Signs and stores it on this phone. Throws when that did not work.
  ///
  /// [incident] is what the person had in front of them. Something that arrived
  /// since then does not count as seen.
  Future<void> say(
    SharedIncident incident, {
    Map<IncidentQuestion, Object> answers = const {},
    String? note,
  }) async {
    final accountId = this.accountId!;
    final picture = incident.picture;
    final change = IncidentChange(
      accountId: accountId,
      incidentId: incident.id,
      answers: {
        for (final MapEntry(key: question, :value) in answers.entries)
          question: IncidentAnswer(
            value,
            seen: picture.seenBy(accountId, question),
          ),
      },
      note: note,
      isDecision: incident.mayDecide && answers.keys.any(picture.isOpen),
    );
    final areas = incident.organisation.regionIds;
    final area = _areaOf(picture) ?? incident.task?.regionId;
    await (await _openStock()).write([
      NewCommand.incidentChange(
        change,
        organisationId: incident.organisation.organisationId,
        // Whoever has areas has to name one of them.
        regionId: areas.contains(area) ? area : areas.firstOrNull,
      ),
    ]);
    await refresh();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

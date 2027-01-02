import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/protocol/message_envelope.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../../account/domain/account_keeper.dart';
import '../../../assignments/domain/assignment.dart';
import '../../domain/organisation_sync.dart';
import '../../domain/sync_stock.dart';

/// What the page shows about the exchange with the organisations.
class UpdatesController extends ChangeNotifier {
  UpdatesController({
    required this.sync,
    required AccountKeeper account,
    required Future<SyncStock> Function() openStock,
    DateTime Function() clock = DateTime.now,
  }) : _keeper = account,
       _openStock = openStock,
       _clock = clock;

  final OrganisationSync sync;
  final AccountKeeper _keeper;
  final Future<SyncStock> Function() _openStock;
  final DateTime Function() _clock;
  bool _isDisposed = false;

  /// Null when nobody is signed in.
  PhoneAccount? account;

  /// The latest about each subject.
  List<ToldCommand> told = const [];

  List<Assignment> _assignments = const [];

  /// What the person was asked to do, as far as they may see it now. Nothing when
  /// the time without internet is over.
  List<Assignment> get assignments => [
    for (final assignment in _assignments)
      if (account?.authorisation
              .grantFor(assignment.organisationId, at: now)
              ?.covers(assignment.regionId) ??
          false)
        assignment,
  ];

  /// What the person said about emergencies, and no server confirmed.
  List<ToldCommand> get openChanges => [
    for (final command in told)
      if (command.payloadType == PayloadType.incidentChanged &&
          command.state != CommandState.received)
        command,
  ];

  /// When everything was fetched the last time. Null before that.
  DateTime? fetchedAt;

  /// Whether the server had more than this phone wanted to fetch.
  bool hasMore = false;

  /// The storage did not take the last thing that the person said.
  bool wasNotKept = false;

  /// The person wanted to take something back, and it was too late.
  bool hasLeft = false;

  DateTime get now => _clock();

  /// Nobody confirmed something that can still arrive.
  bool get hasWaiting => told.any(
    (command) => command.state == CommandState.queued && !command.isTooOld(now),
  );

  List<OrganisationRoleGrant> get organisations =>
      account?.authorisation.snapshot.grants ?? const [];

  /// False when the time without internet is over.
  bool get mayTell => switch (account?.authorisation.statusAt(now)) {
    OfflineAuthorisationStatus.active ||
    OfflineAuthorisationStatus.grace => true,
    _ => false,
  };

  /// For the areas that the person has now. What was said for another one does
  /// not count any more, and only matters when it was refused because of that.
  List<ToldCommand> toldTo(OrganisationRoleGrant organisation) {
    final regions = organisation.regionIds;
    final all = [
      for (final command in told)
        if (command.organisationId == organisation.organisationId &&
            command.payloadType == PayloadType.availabilityChanged)
          command,
    ];
    final current = [
      for (final command in all)
        if (regions.isEmpty
            ? command.regionId == null
            : regions.contains(command.regionId))
          command,
    ];
    if (current.isNotEmpty) return current;
    return [
      for (final command in all)
        if (command.state == CommandState.refused) command,
    ];
  }

  /// Reads everything again. It may have changed in the background.
  Future<void> refresh() async {
    try {
      final account = this.account = await _keeper.load();
      if (account == null) {
        told = const [];
        _assignments = const [];
        fetchedAt = null;
        hasMore = false;
      } else {
        await _read(await _openStock(), account);
      }
    } on Object {
      // The page for checking the phone says that the storage does not open.
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _read(SyncStock stock, PhoneAccount account) async {
    final accountId = account.authorisation.snapshot.accountId;
    told = await stock.told(accountId);
    _assignments = await stock.assignments(accountId);
    final marks = [
      for (final organisation in organisations)
        await stock.bookmark(accountId, organisation.organisationId),
    ];
    hasMore = marks.any((mark) => mark != null && !mark.isComplete);
    fetchedAt = marks.isEmpty || marks.contains(null)
        ? null
        : marks
              .map((mark) => mark!.fetchedAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// "I can help" for a time, or not any more when [lasts] is zero.
  Future<void> tell(
    OrganisationRoleGrant organisation, {
    required Duration lasts,
  }) async {
    final account = this.account;
    if (account == null || !mayTell) return;
    final regions = organisation.regionIds;
    hasLeft = false;
    try {
      await (await _openStock()).write([
        for (final regionId in regions.isEmpty ? const [null] : regions)
          NewCommand.availability(
            accountId: account.authorisation.snapshot.accountId,
            organisationId: organisation.organisationId,
            regionId: regionId,
            lasts: lasts,
          ),
      ]);
      wasNotKept = false;
    } on Object {
      wasNotKept = true;
    }
    await refresh();
  }

  Future<void> takeBack(Iterable<ToldCommand> commands) async {
    hasLeft = false;
    final stock = await _openStock();
    for (final command in commands) {
      if (!await stock.takeBack(command.id)) hasLeft = true;
    }
    await refresh();
  }

  Future<void> updateNow() => sync.updateNow();

  void stop() => sync.stop();

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

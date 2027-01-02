import 'dart:async';
import 'dart:math';

import 'package:rescue_device/device_reading.dart';

import '../../../core/identifiers/opaque_id.dart';
import '../../../core/network/retry_pause.dart';
import '../../account/domain/account_keeper.dart';
import '../../account/domain/account_server.dart';
import 'sync_push.dart';
import 'sync_server.dart';
import 'sync_stock.dart';

/// Why a round did not work.
enum SyncProblem {
  /// Only after the person asked for it. Otherwise it is no problem.
  noInternet,
  noAnswer,

  /// Something else answered, such as the page of a Wi-Fi network that asks for
  /// a password, or a server that is not that of the coordination centre.
  notBelieved,
  refused,
  signInNeeded,

  /// The server wants a pause.
  busy,

  /// The storage of this phone is full or damaged.
  storage,
}

/// Ends a round that the person does not want any more, or that nobody waits for.
class _Stopped implements Exception {
  const _Stopped();
}

/// Ends a round because somebody signed out meanwhile.
class _SignedOut implements Exception {
  const _SignedOut();
}

/// Tells the organisations of this person what waits here, and fetches what is
/// new there. See `docs/protocol/synchronisation-v1.md`.
///
/// It works in rounds, one after the other: first what this phone may do, then
/// what waits, then what is new.
class OrganisationSync {
  OrganisationSync({
    required Future<SyncStock> Function() openStock,
    required SyncServer server,
    required AccountKeeper account,
    required Future<DeviceReading> Function() readDevice,
    required bool Function() usesLittleData,
    required void Function() onChange,
    DateTime Function() clock = DateTime.now,
    Random? random,
    int failures = 0,
  }) : _openStock = openStock,
       _server = server,
       _account = account,
       _readDevice = readDevice,
       _usesLittleData = usesLittleData,
       _onChange = onChange,
       _clock = clock,
       _pause = RetryPause(clock: clock, random: random, failures: failures);

  /// The server may want another time.
  Duration fetchesEvery = const Duration(minutes: 5);

  /// The server blocks a phone at once. This is only how fast the phone itself
  /// learns it, and a new role.
  static const renewsAfter = Duration(hours: 1);

  final Future<SyncStock> Function() _openStock;
  final SyncServer _server;
  final AccountKeeper _account;
  final Future<DeviceReading> Function() _readDevice;
  final bool Function() _usesLittleData;
  final void Function() _onChange;
  final DateTime Function() _clock;
  final RetryPause _pause;

  SyncStock? _stock;
  StreamSubscription<void>? _changes;
  InternetAccess? _internet;
  Timer? _next;
  bool _isOn = false;

  /// How many wait for [workOnce] or [updateNow].
  int _asked = 0;

  /// The next round fetches in any case, and does not wait for a pause.
  bool _isWanted = false;

  /// Completes when the person does not want the round any more.
  var _stop = Completer<void>();
  Future<void> _work = Future.value();
  bool _isWorking = false;
  bool _isStale = false;
  bool _isDisposed = false;

  /// A round that talks with the server is under way.
  bool get isBusy => _isBusy && !_stop.isCompleted;
  bool _isBusy = false;

  /// Null when the last round worked, and before the first one.
  SyncProblem? get problem => _problem;
  SyncProblem? _problem;

  /// The pause is one that the server asked for.
  bool _isCrowded = false;

  /// When the pause after a problem ends.
  DateTime? get nextTryAt => _pause.endsAt;

  /// How often it did not work, one time after the other.
  int get failures => _pause.failures;

  /// Whether somebody is signed in, so that there is something to do.
  bool get isMember => _isMember;
  bool _isMember = false;

  /// When something that waits can leave, as far as this phone knew the last
  /// time that it looked. Null when nothing waits.
  DateTime? get nextWorkAt {
    final (leavesAt, pause) = (_leavesAt, _pause.endsAt);
    if (leavesAt == null || pause == null) return leavesAt;
    return pause.isAfter(leavesAt) ? pause : leavesAt;
  }

  DateTime? _leavesAt;

  /// Works by itself while the app is open.
  void turn({required bool isOn}) {
    if (isOn == _isOn) return;
    _isOn = isOn;
    _next?.cancel();
    if (isOn) unawaited(_wake());
  }

  /// One round, also while this is turned off. For the time when the app is
  /// closed.
  Future<void> workOnce() => _workFor(isWanted: false);

  /// The person asks for it. They need not wait for a pause of the phone, only
  /// for one that the server asked for.
  Future<void> updateNow() => _workFor(isWanted: true);

  Future<void> _workFor({required bool isWanted}) async {
    _asked++;
    _isWanted |= isWanted;
    try {
      await _wake();
    } finally {
      _asked--;
    }
  }

  /// Ends the round that is under way. What is stored stays. The phone goes on
  /// by itself later.
  void stop() {
    if (!isBusy) return;
    _stop.complete();
    _server.close();
    _onChange();
  }

  /// The internet may have come back, or become better.
  void internetChanged() => _wakeWhenOn();

  /// Somebody signed in or out.
  void accountChanged() {
    _pause
      ..end()
      ..forgetFailures();
    _wakeWhenOn();
  }

  void _wakeWhenOn() {
    if (_isOn) unawaited(_wake());
  }

  void dispose() {
    _isDisposed = true;
    _isOn = false;
    _next?.cancel();
    _pause.end();
    unawaited(_changes?.cancel());
    _server.close();
  }

  bool get _mayWork => !_isDisposed && (_isOn || _asked > 0);

  Future<void> _wake() {
    _isStale = true;
    return _isWorking ? _work : _work = _workOn();
  }

  Future<void> _workOn() async {
    _isWorking = true;
    _next?.cancel();
    try {
      while (_isStale && _mayWork) {
        _isStale = false;
        final isWanted = _isWanted;
        _isWanted = false;
        _stop = Completer();
        await _round(isWanted: isWanted);
        if (_stop.isCompleted && !_isWanted) _isStale = false;
      }
    } on Object {
      // The storage may be full or damaged. Nothing is lost, but trying the same
      // over and over would use up the battery.
      _rest(SyncProblem.storage);
    } finally {
      _isWorking = false;
      _isBusy = false;
      if (_isOn) _next = Timer(fetchesEvery, _wakeWhenOn);
      if (!_isDisposed) _onChange();
    }
  }

  Future<void> _round({required bool isWanted}) async {
    final stock = _stock ??= await _openOnce();
    final account = await _account.load();
    _isMember = account != null;
    if (account == null) {
      await _forget(stock);
      return;
    }
    if (account.hasEnded) {
      _problem = SyncProblem.signInNeeded;
    } else if (_problem == SyncProblem.signInNeeded) {
      _problem = null;
    }
    await _look(stock, account);
    if (account.hasEnded) return;

    final device = await _readDevice();
    final before = _internet;
    final internet = _internet = device.internet;
    if (internet == InternetAccess.none) {
      if (isWanted) _problem = SyncProblem.noInternet;
      return;
    }
    if (_pause.isOn && !_mayEndPause(before, internet, isWanted: isWanted)) {
      return;
    }

    final savesData = _usesLittleData() && (device.isMetered ?? true);
    _isBusy = true;
    _onChange();
    try {
      await _renew(stock, olderThan: renewsAfter);
      await _send(stock);
      if (isWanted || !savesData) {
        await _fetch(stock, isWanted: isWanted, savesData: savesData);
      }
      _pause
        ..end()
        ..forgetFailures();
      _problem = null;
    } on _Stopped {
      // Nothing is wrong.
    } on _SignedOut {
      await _forget(stock);
    } on AccountException catch (error) {
      if (error.problem == AccountProblem.deviceRevoked) {
        await _forget(stock);
        return;
      }
      _rest(_problemOf(error.problem), asked: error.comeAgainAfter);
    } finally {
      _isBusy = false;
      if (_isMember) await _look(stock, account);
    }
  }

  /// A busy server gets its pause in any case.
  bool _mayEndPause(
    InternetAccess? before,
    InternetAccess? now, {
    required bool isWanted,
  }) {
    if (_isCrowded) return false;
    if (isWanted) return true;
    if (now == null || before == null || now.index <= before.index) {
      return false;
    }
    _pause.forgetFailures();
    return true;
  }

  Future<SyncStock> _openOnce() async {
    final stock = await _openStock();
    _changes = stock.changes.listen((_) => _wakeWhenOn());
    return stock;
  }

  /// Nobody is signed in any more.
  Future<void> _forget(SyncStock stock) async {
    _isMember = false;
    _problem = null;
    _leavesAt = null;
    _pause
      ..end()
      ..forgetFailures();
    await (await _account.wasBlocked()
        ? stock.forgetAll()
        : stock.keepOnly(null, const []));
  }

  Future<void> _look(SyncStock stock, PhoneAccount account) async {
    DateTime? next;
    for (final WaitingCommand(:leavesAt) in await stock.waiting(
      _idOf(account),
    )) {
      if (next == null || leavesAt.isBefore(next)) next = leavesAt;
    }
    // Before the person signs in again, nothing can leave.
    _leavesAt = _problem == SyncProblem.signInNeeded ? null : next;
  }

  static String _idOf(PhoneAccount account) =>
      account.authorisation.snapshot.accountId;

  /// Learns what this phone may do, and deletes what it may not have any more.
  Future<PhoneAccount> _renew(SyncStock stock, {Duration? olderThan}) async {
    final account = await _ask(() => _account.renew(olderThan: olderThan));
    await stock.keepOnly(
      _idOf(account),
      _organisationsOf(account),
      serverTime: account.authorisation.snapshot.issuedAt,
    );
    return account;
  }

  /// The answer to a question that needs the internet. It is not waited for when
  /// the person stops the round.
  Future<T> _ask<T extends Object>(Future<T?> Function() question) async {
    if (_stop.isCompleted || !_mayWork) throw const _Stopped();
    return _signedIn(
      await Future.any<T?>([
        question(),
        _stop.future.then((_) => throw const _Stopped()),
      ]),
    );
  }

  static T _signedIn<T extends Object>(T? found) =>
      found ?? (throw const _SignedOut());

  static List<String> _organisationsOf(PhoneAccount account) => [
    for (final grant in account.authorisation.snapshot.grants)
      grant.organisationId,
  ];

  Future<void> _send(SyncStock stock) async {
    var most = SyncPush.mostCommands;
    while (true) {
      final accountId = _idOf(_signedIn(await _account.load()));
      final waiting = await stock.waiting(accountId);
      // Not before, because what can leave at once has the time of the look.
      final now = _clock();
      final ready = [
        for (final command in waiting)
          if (!command.leavesAt.isAfter(now)) command,
      ].take(most).toList();
      if (ready.isEmpty) return;

      await stock.haveLeft([for (final command in ready) command.id]);
      final push = SyncPush(newOpaqueId('push'), [
        for (final command in ready) command.message,
      ]);
      final List<CommandResult> results;
      try {
        results = await _ask(
          () => _account.ask((account) => _server.push(account, push)),
        );
      } on AccountException catch (error) {
        if (error.problem != AccountProblem.refused) rethrow;
        // One of them may be broken. It must not hold up the others.
        if (ready.length > 1) {
          most = 1;
        } else {
          await stock.putOff(ready.single.id);
        }
        continue;
      }
      await stock.keepResults(results);
      _onChange();
      if (results.any(_saysNotAllowed)) await _renew(stock);
    }
  }

  static bool _saysNotAllowed(CommandResult result) =>
      result is CommandRefused && result.reason == CommandRefusal.notAllowed;

  Future<void> _fetch(
    SyncStock stock, {
    required bool isWanted,
    required bool savesData,
  }) async {
    final account = _signedIn(await _account.load());
    final accountId = _idOf(account);
    for (final organisationId in _organisationsOf(account)) {
      var isFirst = true;
      while (true) {
        final mark = await stock.bookmark(accountId, organisationId);
        if (!(isWanted && isFirst) && !_isDue(mark)) break;
        // With little data one page is enough. The rest comes another time.
        if (savesData && !isFirst) break;
        final after = mark?.cursor;
        final (:page) = await _ask(
          () => _account.ask(
            (account) async => (
              page: await _server.pull(account, organisationId, after: after),
            ),
          ),
        );
        if (page == null) {
          await _renew(stock);
          break;
        }
        if (page.hasMore && page.cursor == after) {
          // It would go on like this for ever.
          throw const AccountException(AccountProblem.notBelieved);
        }
        await stock.keepPage(
          page,
          accountId: accountId,
          organisationId: organisationId,
          after: after,
        );
        isFirst = false;
      }
    }
  }

  bool _isDue(SyncBookmark? mark) {
    if (mark == null || !mark.isComplete) return true;
    final age = _clock().difference(mark.fetchedAt);
    return age.isNegative || age >= fetchesEvery;
  }

  /// Leaves the server alone for a while.
  void _rest(SyncProblem problem, {Duration? asked}) {
    if (_isDisposed) return;
    _problem = problem;
    // Only the person can do something about it.
    if (problem == SyncProblem.signInNeeded) return;
    _isCrowded = problem == SyncProblem.busy;
    _pause.begin(
      _wakeWhenOn,
      asked: asked,
      isLongest: problem == SyncProblem.refused,
    );
  }

  static SyncProblem _problemOf(AccountProblem problem) => switch (problem) {
    AccountProblem.noAnswer => SyncProblem.noAnswer,
    AccountProblem.notBelieved => SyncProblem.notBelieved,
    AccountProblem.signInNeeded => SyncProblem.signInNeeded,
    AccountProblem.busy => SyncProblem.busy,
    _ => SyncProblem.refused,
  };
}

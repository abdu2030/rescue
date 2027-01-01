import 'dart:async';
import 'dart:math';

import 'package:rescue_device/device_reading.dart';

import '../../../core/identifiers/opaque_id.dart';
import '../../../core/network/retry_pause.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/gateway_batch.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../core/protocol/refusal_pauses.dart';
import 'coordination_server.dart';
import 'upload_stock.dart';

/// Hands the reports on this phone to the coordination centre while there is
/// internet: its own, and those that it carries for others.
///
/// One small batch after the other. So a new SOS never waits behind a long queue,
/// and little is repeated when the connection breaks.
class ServerUploads {
  ServerUploads({
    required Future<UploadStock> Function() openStock,
    required CoordinationServer server,
    required Future<InternetAccess?> Function() readInternet,
    required void Function() onChange,
    DateTime Function() clock = DateTime.now,
    Random? random,
    int failures = 0,
  }) : _openStock = openStock,
       _server = server,
       _readInternet = readInternet,
       _onChange = onChange,
       _clock = clock,
       _pause = RetryPause(clock: clock, random: random, failures: failures);

  /// How soon this phone notices that there is internet again.
  static const internetCheck = Duration(seconds: 30);

  /// While the app is closed, nobody remembers how often something was refused.
  static const _refusedRest = Duration(hours: 1);

  /// For [RefusalPauses], which knows other phones by their name.
  static const _serverName = 'server';

  final Future<UploadStock> Function() _openStock;
  final CoordinationServer _server;
  final Future<InternetAccess?> Function() _readInternet;
  final void Function() _onChange;
  final DateTime Function() _clock;

  /// Runs while the server is left alone after a problem.
  final RetryPause _pause;

  final _refusals = RefusalPauses();
  UploadStock? _stock;
  StreamSubscription<void>? _changes;
  InternetAccess? _internet;

  /// The last request, while nobody knows whether it arrived.
  GatewayBatch? _open;

  /// What the server was asked to take since its last answer.
  final _tried = <(String, String)>{};
  Timer? _next;
  bool _isOn = false;

  /// How many wait for [workOnce].
  int _asked = 0;
  Future<void> _work = Future.value();
  bool _isWorking = false;
  bool _isStale = false;
  bool _isDisposed = false;

  /// When the server answered for the last time.
  DateTime? get answeredAt => _answeredAt;
  DateTime? _answeredAt;

  /// Null when the last try worked, and before the first one.
  ServerProblem? get problem => _problem;
  ServerProblem? _problem;

  /// When the pause after a problem ends.
  DateTime? get nextTryAt => _pause.endsAt;

  /// How often it did not work, one time after the other.
  int get failures => _pause.failures;

  /// When there is something to do again, as far as this phone knew the last time
  /// that it looked. Null when nothing waits.
  DateTime? get nextWorkAt => _nextWorkAt;
  DateTime? _nextWorkAt;

  /// Whether an SOS is among what waits.
  bool get hasUrgent => _hasUrgent;
  bool _hasUrgent = false;

  /// Looks for reports by itself while the app is open or an SOS is active.
  void turn({required bool isOn}) {
    if (isOn == _isOn) return;
    _isOn = isOn;
    _next?.cancel();
    if (isOn) unawaited(_wake());
  }

  void dispose() {
    _isDisposed = true;
    _isOn = false;
    _next?.cancel();
    _pause.end();
    unawaited(_changes?.cancel());
    _server.close();
  }

  /// Hands over what can leave now, also while this is turned off. For the time
  /// when the app is closed.
  Future<void> workOnce() async {
    _asked++;
    try {
      await _wake();
    } finally {
      _asked--;
    }
  }

  /// The internet may have come back, or become better.
  void internetChanged() {
    if (_isOn) unawaited(_wake());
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
      while (_isStale) {
        _isStale = false;
        if (_stock case final stock? when !_mayWork) await _look(stock);
        while (_mayWork && await _uploadNext()) {}
      }
    } on Object {
      // The storage may be full or damaged. Nothing is lost, but trying the same
      // over and over would use up the battery.
      _rest();
    } finally {
      _isWorking = false;
      // Whoever plans the next work has to know it, also when another phone
      // handed something over while nobody looks at this one.
      if (_told != _waiting) _tell();
    }
  }

  /// Whether something waits, and whether an SOS does.
  (bool, bool) get _waiting => (_nextWorkAt != null, _hasUrgent);
  var _told = (false, false);

  void _tell() {
    if (_isDisposed) return;
    _told = _waiting;
    _onChange();
  }

  /// What can leave now, the most important first.
  Future<List<UploadItem>> _look(UploadStock stock) async {
    final items = await stock.load();
    final now = _clock();
    final ready = [
      for (final item in items)
        if (!item.leavesAt.isAfter(now) &&
            !_refusals.contains(item, deviceId: _serverName, now: now))
          item,
    ];
    _hasUrgent = items.any((item) => item.priority == MessagePriority.critical);
    _nextWorkAt = switch (items) {
      [] => null,
      _ when ready.isNotEmpty => now,
      // They wait for their turn, or until the server is asked once more.
      _ => _turnOf(items, now),
    };
    return ready;
  }

  /// Returns true when there may be more to do right away.
  Future<bool> _uploadNext() async {
    final stock = _stock ??= await _openOnce();
    final ready = await _look(stock);
    if (ready.isEmpty) {
      if (_nextWorkAt != null) _lookAgain(RetryPause.longest);
      return false;
    }
    if (!await _mayTry(ready.first)) {
      _nextWorkAt = _pause.endsAt ?? _nextWorkAt;
      _lookAgain(internetCheck);
      return false;
    }

    final chosen = <(UploadItem, SignedMessage)>[];
    for (final item in ready) {
      // An SOS does not wait until less important reports have arrived too.
      if (item.priority != ready.first.priority ||
          chosen.length == GatewayBatch.mostMessages) {
        break;
      }
      if (await stock.give(item) case final message?) {
        chosen.add((item, message));
      } else {
        _refuse(item);
      }
    }
    if (chosen.isEmpty) return true;
    return _handOver(stock, chosen);
  }

  /// The first turn of all. Without one, the server refused it a moment ago.
  static DateTime _turnOf(List<UploadItem> items, DateTime now) => items
      .map(
        (item) =>
            item.leavesAt.isAfter(now) ? item.leavesAt : now.add(_refusedRest),
      )
      .reduce((a, b) => a.isBefore(b) ? a : b);

  Future<bool> _handOver(
    UploadStock stock,
    List<(UploadItem, SignedMessage)> chosen,
  ) async {
    final fresh = GatewayBatch(newOpaqueId('bat'), [
      for (final (_, message) in chosen) message,
    ]);
    final batch = switch (_open) {
      final open? when open.hasSameMessagesAs(fresh) => open,
      _ => fresh,
    };
    _open = batch;
    _tried.addAll([for (final (item, _) in chosen) _nameOf(item)]);

    final List<SignedMessage?> receipts;
    try {
      receipts = await _server.handOver(batch);
    } on ServerException catch (error) {
      if (!error.mayHaveArrived) _open = null;
      _rest(error);
      if (error.mayHaveArrived) {
        for (final (item, _) in chosen) {
          await stock.wasNotReceived(item, PassOnFailure.noAnswerOfServer);
        }
      }
      return false;
    }

    _open = null;
    var doubts = 0;
    for (final (i, (item, message)) in chosen.indexed) {
      final receipt = receipts[i];
      if (receipt != null && await stock.wasReceived(message, receipt)) {
        continue;
      }
      // Only this one waits for a while, not everything behind it.
      _refuse(item);
      if (receipt == null) {
        await stock.wasNotReceived(item, PassOnFailure.refusedByServer);
      } else {
        doubts++;
      }
    }
    if (doubts == chosen.length) {
      _rest(const ServerException(ServerProblem.notBelieved));
      return false;
    }
    _pause
      ..end()
      ..forgetFailures();
    _tried.clear();
    _problem = null;
    _answeredAt = _clock();
    _tell();
    return true;
  }

  Future<UploadStock> _openOnce() async {
    final stock = await _openStock();
    _changes = stock.changes.listen((_) => unawaited(_wake()));
    return stock;
  }

  /// Whether to ask the server now. After a problem it is left alone, except for
  /// a new SOS and when the internet has become better.
  Future<bool> _mayTry(UploadItem first) async {
    final before = _internet;
    final internet = _internet = await _readInternet();
    if (internet == InternetAccess.none) return false;
    if (!_pause.isOn) return true;
    if (internet != null && before != null && internet.index > before.index) {
      _pause.forgetFailures();
      return true;
    }
    return first.priority == MessagePriority.critical &&
        !_tried.contains(_nameOf(first));
  }

  /// Leaves the server alone for a while. Without an [error] this phone itself has
  /// a problem.
  void _rest([ServerException? error]) {
    if (_isDisposed) return;
    _pause.begin(
      () => unawaited(_wake()),
      asked: error?.comeAgainAfter,
      isLongest: error?.problem == ServerProblem.refused,
    );
    _nextWorkAt = _pause.endsAt;
    // To have to wait after many answers is no problem.
    if (error?.problem case final it? when it != ServerProblem.busy) {
      _problem = it;
    }
    _lookAgain(internetCheck);
    _tell();
  }

  void _lookAgain(Duration after) {
    _next?.cancel();
    if (_isOn) _next = Timer(after, () => unawaited(_wake()));
  }

  void _refuse(UploadItem item) => _refusals.add(
    keyId: item.keyId,
    messageId: item.messageId,
    deviceId: _serverName,
    now: _clock(),
  );

  static (String, String) _nameOf(NamedMessage item) =>
      (item.keyId, item.messageId);
}

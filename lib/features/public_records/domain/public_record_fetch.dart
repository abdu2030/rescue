import 'dart:async';
import 'dart:math';

import 'package:rescue_device/device_reading.dart';

import '../../../core/network/retry_pause.dart';
import 'public_records.dart';
import 'record_server.dart';
import 'records_stock.dart';

/// Fetches what the server tells everybody: alerts, blocked phones, emergency
/// numbers, and more. See `docs/protocol/public-records-v1.md`.
class PublicRecordFetch {
  PublicRecordFetch({
    required Future<RecordsStock> Function() openStock,
    required RecordServer server,
    required Future<DeviceReading> Function() readDevice,
    required bool Function() usesLittleData,
    required void Function() onChange,
    DateTime Function() clock = DateTime.now,
    Random? random,
    int failures = 0,
  }) : _openStock = openStock,
       _server = server,
       _readDevice = readDevice,
       _usesLittleData = usesLittleData,
       _onChange = onChange,
       _clock = clock,
       _pause = RetryPause(clock: clock, random: random, failures: failures);

  /// At least, where data costs money and the person wants to use little.
  static const _littleDataEvery = Duration(hours: 1);

  final Future<RecordsStock> Function() _openStock;
  final RecordServer _server;
  final Future<DeviceReading> Function() _readDevice;
  final bool Function() _usesLittleData;
  final void Function() _onChange;
  final DateTime Function() _clock;
  final RetryPause _pause;

  RecordsStock? _stock;
  InternetAccess? _internet;
  Timer? _next;
  bool _isOn = false;

  /// How many wait for [workOnce].
  int _asked = 0;
  Future<void> _work = Future.value();
  bool _isWorking = false;
  bool _isStale = false;
  bool _isDisposed = false;

  /// As far as this phone knew the last time that it looked.
  ServiceSettings get settings => _settings;
  ServiceSettings _settings = const ServiceSettings();

  /// Works by itself while the app is open.
  void turn({required bool isOn}) {
    if (isOn == _isOn) return;
    _isOn = isOn;
    _next?.cancel();
    _wakeWhenOn();
  }

  /// One round, also while this is turned off. For the time when the app is
  /// closed.
  Future<void> workOnce() async {
    _asked++;
    try {
      await _wake();
    } finally {
      _asked--;
    }
  }

  /// The internet may have come back, or become better.
  void internetChanged() => _wakeWhenOn();

  void dispose() {
    _isDisposed = true;
    _isOn = false;
    _next?.cancel();
    _pause.end();
    _server.close();
  }

  bool get _mayWork => !_isDisposed && (_isOn || _asked > 0);

  void _wakeWhenOn() {
    if (_isOn) unawaited(_wake());
  }

  Future<void> _wake() {
    _isStale = true;
    return _isWorking ? _work : _work = _workOn();
  }

  Future<void> _workOn() async {
    _isWorking = true;
    _next?.cancel();
    var next = _settings.recordsEvery;
    try {
      while (_isStale && _mayWork) {
        _isStale = false;
        next = await _round();
      }
    } on NotFetchedException catch (error) {
      _rest(asked: error.comeAgainAfter);
    } on Object {
      // The storage may be full or damaged. Trying the same over and over would
      // use up the battery.
      _rest();
    } finally {
      _isWorking = false;
      if (_isOn) _next = Timer(next, _wakeWhenOn);
      if (!_isDisposed) _onChange();
    }
  }

  /// Returns when to look again.
  Future<Duration> _round() async {
    final stock = _stock ??= await _openStock();
    _settings = await stock.settings();
    final device = await _readDevice();
    final before = _internet;
    final internet = _internet = device.internet;
    final every = _settings.recordsEvery;
    if (internet == InternetAccess.none) return every;
    if (_pause.isOn && !_isBetter(before, internet)) return every;

    final savesData = _usesLittleData() && (device.isMetered ?? true);
    final usual = savesData && every < _littleDataEvery
        ? _littleDataEvery
        : every;
    var mark = await stock.bookmark();
    if (mark != null && (mark.isComplete || savesData)) {
      final age = _clock().difference(mark.fetchedAt);
      // A clock that was set back must not hold up anything.
      if (!age.isNegative && age < usual) return usual - age;
    }
    do {
      if (!_mayWork) return usual;
      final after = mark?.cursor;
      final page = await _server.pull(after: after);
      // It would go on like this for ever.
      if (page.hasMore && page.cursor == after) {
        throw const NotFetchedException();
      }
      await stock.keepPage(page, after: after);
      mark = await stock.bookmark();
      // With little data one page is enough. The rest comes another time.
    } while (!savesData && !(mark?.isComplete ?? true));
    _settings = await stock.settings();
    _pause
      ..end()
      ..forgetFailures();
    return usual;
  }

  bool _isBetter(InternetAccess? before, InternetAccess? now) {
    if (now == null || before == null || now.index <= before.index) {
      return false;
    }
    _pause.forgetFailures();
    return true;
  }

  void _rest({Duration? asked}) {
    if (!_isDisposed) _pause.begin(_wakeWhenOn, asked: asked);
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import '../../domain/phone_links.dart';
import '../../domain/search_profile.dart';

/// Looks for phones nearby whenever that is possible and wanted.
///
/// Everything that changes leads to one more look at what is true now. So the
/// search also comes back by itself after Bluetooth was off, after a permission
/// was given in the settings, and after a problem with the radio.
class NearbyPhonesController extends ChangeNotifier {
  NearbyPhonesController({
    required MeshTransport transport,
    required String network,
    required BackgroundNotice Function() notice,
    SearchProfile profile = SearchProfile.normal,
    DateTime Function() clock = DateTime.now,
  }) : _transport = transport,
       _network = network,
       _notice = notice,
       _usualProfile = profile,
       _clock = clock {
    _events = _transport.events.listen(_onEvent);
  }

  /// Then nobody can follow this phone by its name any more (PEER-006).
  static const nameLifetime = Duration(minutes: 15);
  static const _firstRetry = Duration(seconds: 15);
  static const _longestRetry = Duration(minutes: 5);

  final MeshTransport _transport;
  final String _network;
  final BackgroundNotice Function() _notice;
  final SearchProfile _usualProfile;
  final DateTime Function() _clock;
  final _random = Random.secure();
  late final StreamSubscription<TransportEvent> _events;

  TransportReading? _reading;
  bool _wasRead = false;

  /// Null until it is known what the person chose. Until then the radio stays
  /// off, because somebody may hide.
  bool? _isOn;
  bool _isVisible = false;
  bool _isUrgent = false;

  String? _name;
  late DateTime _namedAt;

  /// What runs now.
  SearchProfile? _running;

  /// Bluetooth was off for a moment, and nothing found others since.
  bool _isInterrupted = false;
  PhoneLinks? _links;
  bool _worksInBackground = false;

  int? _problem;
  int _problems = 0;
  Timer? _retry;

  bool _isAsking = false;
  Future<void>? _settling;
  bool _isStale = false;
  bool _isDisposed = false;

  /// Null when the phone does not say.
  TransportReading? get reading => _reading;

  /// False until the phone was asked for the first time.
  bool get wasRead => _wasRead;

  /// False when the person switched the search off.
  bool get isOn => _isOn ?? true;

  /// The number of the problem that keeps the search from starting.
  int? get problem => _problem;

  /// Phones that this one is connected to. Null while it does not look for any,
  /// because then nothing is known.
  int? get connected => _running == null ? null : _links?.connected;

  /// Phones that were found, but not connected yet.
  int get waiting => _links?.waiting ?? 0;

  /// The app is on the screen, or not any more.
  void showApp({required bool isVisible}) {
    _isVisible = isVisible;
    unawaited(refresh());
  }

  /// Null while it is not known what the person chose.
  void turn({required bool? isOn}) {
    if (_isOn == isOn) return;
    _isOn = isOn;
    // At once, also in the middle of a start. Somebody may hide.
    if (isOn == false) unawaited(_transport.stopSearch());
    unawaited(refresh());
  }

  /// During an SOS.
  void hurry({required bool isUrgent}) {
    if (_isUrgent == isUrgent) return;
    _isUrgent = isUrgent;
    unawaited(refresh());
  }

  Future<void> askPermission() async {
    if (_isAsking) return;
    _isAsking = true;
    final reading = await _transport.askPermission();
    _isAsking = false;
    if (_isDisposed) return;
    _show(reading);
    await refresh();
  }

  Future<bool> askForBluetooth() => _transport.askForBluetooth();

  Future<void> refresh() {
    _isStale = true;
    return _settling ??= _settle();
  }

  Future<void> _settle() async {
    while (_isStale && !_isDisposed) {
      // Several changes at once lead to one look.
      await null;
      _isStale = false;
      final reading = await _transport.read();
      if (_isDisposed) return;
      _show(reading);
      await _adjust();
      if (!_isDisposed) notifyListeners();
    }
    // In the same step as the last check, so that no change is missed.
    _settling = null;
  }

  void _show(TransportReading? reading) {
    _wasRead = true;
    // Only the answer to a question tells that Android does not ask any more.
    final staysBlocked =
        _reading?.state == TransportState.permissionBlocked &&
        reading?.state == TransportState.needsPermission;
    if (!staysBlocked) _reading = reading;
  }

  SearchProfile? get _wanted {
    if (!(_isOn ?? false) || _reading?.state != TransportState.ready) {
      return null;
    }
    final profile = _isUrgent ? SearchProfile.urgent : _usualProfile;
    return _isVisible || profile.worksInBackground ? profile : null;
  }

  /// Also while Bluetooth is off. Android refuses to begin it later, when the
  /// app is not visible.
  bool get _wantsBackground =>
      _isUrgent &&
      (_isOn ?? false) &&
      switch (_reading?.state) {
        TransportState.ready || TransportState.bluetoothOff => true,
        _ => false,
      };

  Future<void> _adjust() async {
    _retry?.cancel();
    if (_wantsBackground != _worksInBackground) {
      final wants = _wantsBackground;
      final isDone = await _transport.keepWorking(wants ? _notice() : null);
      _worksInBackground = wants && isDone;
    }
    if (_isDisposed) return;
    final wanted = _wanted;
    final isRunning = _running != null;
    if (wanted == null) {
      _end();
      _problem = null;
      _problems = 0;
      return isRunning ? _transport.stopSearch() : null;
    }
    if (wanted == _running && !_isInterrupted) return;

    _end();
    _isInterrupted = false;
    final name = _currentName();
    // Other phones may answer before the start is complete.
    _links = PhoneLinks(
      transport: _transport,
      name: name,
      onChange: notifyListeners,
    );
    final problem = await _transport.startSearch(
      SearchSettings(
        network: _network,
        name: name,
        isLowPower: wanted.isLowPower,
      ),
    );
    if (_isDisposed) return;
    _problem = problem;
    if (problem == null) {
      _running = wanted;
      _problems = 0;
      return;
    }
    _end();
    final pause = _firstRetry * pow(2, min(_problems++, 10));
    _retry = Timer(
      pause < _longestRetry ? pause : _longestRetry,
      () => unawaited(refresh()),
    );
  }

  void _end() {
    _running = null;
    _links?.dispose();
    _links = null;
  }

  void _onEvent(TransportEvent event) {
    switch (event) {
      case TransportChanged():
        _isInterrupted = true;
        unawaited(refresh());
      case PeerEvent():
        _links?.handle(event);
    }
  }

  /// The same one after a short break, so that phones nearby recognise this one.
  String _currentName() {
    final now = _clock();
    if (_name case final name? when now.difference(_namedAt) < nameLifetime) {
      return name;
    }
    _namedAt = now;
    return _name = [
      for (var i = 0; i < 8; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _retry?.cancel();
    _end();
    unawaited(_events.cancel());
    super.dispose();
  }
}

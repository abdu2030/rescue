import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:rescue_device/device_reading.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';
import 'package:rescue_mesh_transport/secure_session.dart';

import '../../../../core/device/supply_level.dart';
import '../../../../core/protocol/phone_capabilities.dart';
import '../../../../core/security/session_proof.dart';
import '../../domain/known_phones.dart';
import '../../domain/message_exchange.dart';
import '../../domain/message_stock.dart';
import '../../domain/phone_handshake.dart';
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
    required SecureSessions sessions,
    required SessionProver prover,
    required Future<KnownPhones> Function() openKnownPhones,
    required Future<MessageStock> Function() openStock,
    required Future<DeviceReading> Function() readDevice,
    required String network,
    required BackgroundNotice Function() notice,
    SearchProfile profile = SearchProfile.normal,
    DateTime Function() clock = DateTime.now,
    Random? random,
  }) : _transport = transport,
       _openKnownPhones = openKnownPhones,
       _readDevice = readDevice,
       _network = network,
       _notice = notice,
       _usualProfile = profile,
       _clock = clock,
       _exchanges = MessageExchanges(
         openStock: openStock,
         clock: clock,
         readSupplies: () async {
           final device = await readDevice();
           return (
             battery: batteryLevelOf(device),
             space: spaceLevelOf(device),
           );
         },
       ),
       _random = random ?? Random.secure() {
    _handshake = PhoneHandshake(
      sessions: sessions,
      prover: prover,
      network: network,
      isBlocked: _isBlocked,
      readCapabilities: _readCapabilities,
      clock: clock,
      random: _random,
    );
    _events = _transport.events.listen(_onEvent);
    unawaited(_loadKnown());
  }

  /// Then nobody can follow this phone by its name any more (PEER-006). The
  /// connections end with the name, because the radio keeps its own number for
  /// this phone as long as one of them is left.
  static const nameLifetime = Duration(minutes: 15);
  static const _firstRetry = Duration(seconds: 15);

  /// Another power needs a new start of the radio, which ends all connections.
  /// They come back after about 15 seconds. So an SOS, which waits 10 seconds,
  /// or its cancellation goes to the phones that are connected first.
  static const powerPatience = Duration(seconds: 20);
  static const _longestRetry = Duration(minutes: 5);

  final MeshTransport _transport;
  final Future<KnownPhones> Function() _openKnownPhones;
  final Future<DeviceReading> Function() _readDevice;
  late final PhoneHandshake _handshake;
  final String _network;
  final BackgroundNotice Function() _notice;
  final SearchProfile _usualProfile;
  final DateTime Function() _clock;
  final MessageExchanges _exchanges;
  final Random _random;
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

  /// The search has to begin again: Bluetooth was off for a moment, and nothing
  /// found others since, or the name of this phone is too old.
  bool _isInterrupted = false;
  PhoneLinks? _links;
  bool _worksInBackground = false;

  int? _problem;
  int _problems = 0;
  Timer? _retry;
  Timer? _renewal;

  /// Until the search begins again with another power.
  Timer? _powerChange;

  KnownPhones? _knownPhones;
  List<KnownPhone> _known = const [];
  Set<String> _withdrawn = const {};
  Refusal? _lastRefusal;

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

  /// Phones that this one has a protected connection to. Null while it does not
  /// look for any, because then nothing is known.
  int? get connected => _running == null ? null : _links?.proven.length;

  List<ProvenPhone> get phones => _links?.proven ?? const [];

  /// Phones that were found, but cannot be used yet.
  int get waiting => _links?.waiting ?? 0;

  DateTime get now => _clock();

  /// The devices that the person decided about.
  List<KnownPhone> get known => _known;

  KnownPhone? knownPhone(String deviceId) =>
      _known.where((phone) => phone.deviceId == deviceId).firstOrNull;

  /// Whether an organisation blocked the phone. Then it is no more than the
  /// phone of a guest, whatever the person decided before.
  bool isWithdrawn(String deviceId) => _withdrawn.contains(deviceId);

  /// An organisation may have blocked another phone.
  Future<void> reloadKnown() => _loadKnown();

  /// Why the last phone was turned away. Null after another one was connected.
  Refusal? get lastRefusal => _lastRefusal;

  /// The person compared the codes on both phones. Returns false when the
  /// answer could not be kept.
  Future<bool> compare(ProvenPhone phone, {required bool isSame}) async {
    // Also when it cannot be kept.
    if (!isSame) _links?.turnAway(phone.device.deviceId);
    return _change(
      (known) => known.decide(
        phone.device,
        isSame ? PhoneTrust.compared : PhoneTrust.blocked,
      ),
    );
  }

  /// Returns false when that did not work.
  Future<bool> forget(String deviceId) =>
      _change((known) => known.forget(deviceId));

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

  Future<bool> _change(Future<void> Function(KnownPhones known) action) async {
    try {
      final known = _knownPhones ??= await _openKnownPhones();
      await action(known);
      _known = await known.load();
      _withdrawn = await known.loadWithdrawn();
    } on Object {
      return false;
    }
    if (!_isDisposed) notifyListeners();
    return true;
  }

  Future<bool> _loadKnown() => _change((_) async {});

  /// Every phone may connect that this person did not turn away. An SOS must also
  /// pass strangers, phones that an organisation blocked, and a phone whose
  /// storage is damaged.
  Future<bool> _isBlocked(String deviceId) async {
    if (_knownPhones == null) await _loadKnown();
    return knownPhone(deviceId)?.trust == PhoneTrust.blocked;
  }

  /// Measured for each connection. A new name ends all of them after 15 minutes,
  /// so no phone holds an older answer.
  Future<PhoneCapabilities> _readCapabilities() async {
    const limit = Duration(seconds: 1);
    final (device, takes) = await (
      _readDevice().timeout(limit, onTimeout: () => const DeviceReading()),
      _exchanges.takes().timeout(limit, onTimeout: () => const {}),
    ).wait;
    return PhoneCapabilities.ofThisVersion(
      takes: takes,
      battery: batteryLevelOf(device),
      space: spaceLevelOf(device),
    );
  }

  void _onProven(ProvenPhone phone) {
    _lastRefusal = null;
    final deviceId = phone.device.deviceId;
    if (knownPhone(deviceId) == null) return;
    unawaited(_change((known) => known.see(deviceId)));
  }

  void _onRefused(Refusal reason) {
    _lastRefusal = reason;
    unawaited(_change((known) => known.countRefusal(reason)));
  }

  void _onLinksChange() {
    // Nobody is left who could take something first.
    if (_powerChange != null && phones.isEmpty) unawaited(refresh());
    notifyListeners();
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
    if (_running case final running? when !_isInterrupted) {
      if (wanted.isLowPower == running.isLowPower) {
        _powerChange?.cancel();
        _powerChange = null;
        _running = wanted;
        return;
      }
      if (_links!.proven.isNotEmpty) {
        _powerChange ??= Timer(powerPatience, () {
          _isInterrupted = true;
          unawaited(refresh());
        });
        return;
      }
    }

    _end();
    _isInterrupted = false;
    final name = _currentName();
    // Other phones may answer before the start is complete.
    _links = PhoneLinks(
      transport: _transport,
      name: name,
      prove: _handshake.run,
      converse: _exchanges.run,
      onProven: _onProven,
      onRefused: _onRefused,
      onChange: _onLinksChange,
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
      _renewal = Timer(nameLifetime - _nameAge, _renewName);
      return;
    }
    _end();
    final pause = _firstRetry * pow(2, min(_problems++, 10));
    _retry = Timer(
      pause < _longestRetry ? pause : _longestRetry,
      () => unawaited(refresh()),
    );
  }

  /// Also right when somebody set the clock back.
  Duration get _nameAge => _clock().difference(_namedAt).abs();

  void _renewName() {
    _name = null;
    _isInterrupted = true;
    unawaited(refresh());
  }

  void _end() {
    _running = null;
    _renewal?.cancel();
    _powerChange?.cancel();
    _powerChange = null;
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
        // Timers stand still while the phone sleeps deeply.
        if (_running != null && _name != null && _nameAge >= nameLifetime) {
          _renewName();
        }
    }
  }

  /// The same one after a short break, so that phones nearby recognise this one.
  String _currentName() {
    if (_name case final name? when _nameAge < nameLifetime) return name;
    _namedAt = _clock();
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
    _exchanges.dispose();
    unawaited(_events.cancel());
    super.dispose();
  }
}

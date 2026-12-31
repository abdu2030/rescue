import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:rescue_mesh_transport/mesh_transport.dart';

/// What lies between several phones. It finds, asks, connects, and loses phones
/// as Bluetooth does, at the pretended time of a widget test.
class PretendAir {
  PretendAir({
    required this.now,
    int seed = 1,
    this.bytesPerSecond = 20000,
    this.breaksAfter,
  }) : random = Random(seed);

  final DateTime Function() now;
  final Random random;

  /// Each phone has only one radio for everything that it sends and receives.
  int bytesPerSecond;

  /// A poor radio loses a connection after about so many bytes.
  int? breaksAfter;

  final _radios = <AirRadio>[];
  final _near = <(AirRadio, AirRadio)>{};
  final _links = <_Link>[];
  int _addresses = 0;

  /// What all radios sent.
  int bytes = 0;

  AirRadio radio() {
    final radio = AirRadio._(this);
    _radios.add(radio);
    return radio;
  }

  bool areNear(AirRadio a, AirRadio b) =>
      _near.contains((a, b)) || _near.contains((b, a));

  /// They come close enough to hear each other.
  void bring(AirRadio a, AirRadio b) {
    if (areNear(a, b)) return;
    _near.add((a, b));
    _letFind(a, b);
    _letFind(b, a);
  }

  /// They walk away from each other. Both notice it a little later.
  void part(AirRadio a, AirRadio b) {
    _near
      ..remove((a, b))
      ..remove((b, a));
    for (final link in [..._links]) {
      if (link.isBetween(a, b)) _lose(link);
    }
    for (final (one, other) in [(a, b), (b, a)]) {
      final address = other._address;
      _later(const Duration(seconds: 30), () {
        if (address == null || areNear(one, other)) return;
        if (one._found.remove(address)) one._tell(PeerLost(address));
      });
    }
  }

  void _later(
    Duration most,
    void Function() action, {
    Duration from = Duration.zero,
  }) {
    Timer(from + (most - from) * random.nextDouble(), action);
  }

  void _letFind(AirRadio one, AirRadio other) {
    final (from, to) = (one._address, other._address);
    if (from == null || to == null) return;
    if (one._settings!.network != other._settings!.network) return;
    _later(const Duration(seconds: 10), () {
      if (one._address != from || other._address != to) return;
      if (!areNear(one, other) || !one._found.add(to)) return;
      one._tell(PeerFound(to, name: other._settings!.name));
    });
  }

  /// Nobody hears anything any more, but it takes some time until both know.
  void _lose(_Link link) {
    if (link.isLost) return;
    link.isLost = true;
    for (final end in [link.a, link.b]) {
      _later(const Duration(seconds: 12), () => link.tellEnd(end));
    }
    Timer(const Duration(seconds: 12), () => _links.remove(link));
  }
}

/// The radio of one phone.
class AirRadio implements MeshTransport {
  AirRadio._(this._air);

  final PretendAir _air;
  final _events = StreamController<TransportEvent>.broadcast(sync: true);
  final _found = <String>{};
  SearchSettings? _settings;

  /// Where others find this phone. Another one after each start.
  String? _address;
  DateTime _freeAt = DateTime.utc(0);
  TransportState state = TransportState.ready;

  void _tell(TransportEvent event) => _events.add(event);

  /// The person switches Bluetooth off or on.
  void switchBluetooth({required bool isOn}) {
    state = isOn ? TransportState.ready : TransportState.bluetoothOff;
    if (!isOn) unawaited(stopSearch());
    _tell(const TransportChanged());
  }

  @override
  Stream<TransportEvent> get events => _events.stream;

  @override
  Future<TransportReading?> read() async => TransportReading(state: state);

  @override
  Future<TransportReading?> askPermission() => read();

  @override
  Future<bool> askForBluetooth() async => false;

  @override
  Future<bool> keepWorking(BackgroundNotice? notice) async => true;

  @override
  Future<int?> startSearch(SearchSettings settings) async {
    await stopSearch();
    if (state != TransportState.ready) return 1;
    _settings = settings;
    final address = _address = '${_air._addresses++}';
    for (final other in _air._radios) {
      if (other == this || !_air.areNear(this, other)) continue;
      // What it knows about the old address stays for a while.
      _air
        .._letFind(this, other)
        .._letFind(other, this);
    }
    return _address == address ? null : 1;
  }

  @override
  Future<void> stopSearch() async {
    final address = _address;
    _address = null;
    _found.clear();
    for (final link in [..._air._links]) {
      if (link.isOf(this)) _air._lose(link..hasLeft.add(this));
    }
    if (address == null) return;
    Timer(const Duration(seconds: 50), () {
      for (final other in _air._radios) {
        if (other._found.remove(address)) other._tell(PeerLost(address));
      }
    });
  }

  _Link? _link(String peer) => _air._links
      .where((link) => link.isOf(this) && !link.hasLeft.contains(this))
      .where((link) => link.nameOfOther(this) == peer)
      .firstOrNull;

  @override
  Future<void> connect(String peer) async {
    final other = _air._radios
        .where((radio) => radio._address == peer)
        .firstOrNull;
    final from = _address;
    if (other == null || !_air.areNear(this, other)) {
      Timer(const Duration(seconds: 10), () => _tell(ConnectionFailed(peer)));
      return;
    }
    // Whoever is asked sees another address than the one that it found.
    final link = _Link(this, other, peer, '${_air._addresses++}');
    _air._links.add(link);
    _air._later(from: _second, const Duration(seconds: 4), () {
      if (link.isLost || _address != from || other._address != peer) {
        return _air._lose(link);
      }
      _tell(PeerAsks(peer, name: other._settings!.name));
      other._tell(PeerAsks(link.addressOfA, name: _settings!.name));
    });
  }

  static const _second = Duration(seconds: 1);

  @override
  Future<void> accept(String peer) async {
    final link = _link(peer);
    if (link == null || link.isLost) return;
    link.accepted.add(this);
    if (link.accepted.length < 2) return;
    _air._later(_second, () {
      if (link.isLost) return;
      link.isOpen = true;
      for (final end in [link.a, link.b]) {
        end._tell(PeerConnected(link.nameOfOther(end)));
      }
    });
  }

  @override
  Future<void> reject(String peer) => disconnect(peer);

  @override
  Future<void> disconnect(String peer) async {
    final link = _link(peer);
    if (link != null) _air._lose(link..hasLeft.add(this));
  }

  @override
  Future<void> send(String peer, Uint8List data) async {
    final link = _link(peer);
    if (link == null || !link.isOpen) return;
    final other = link.other(this);
    final now = _air.now();
    var start = now;
    for (final radio in [this, other]) {
      if (radio._freeAt.isAfter(start)) start = radio._freeAt;
    }
    _air.bytes += data.length;
    final end = start.add(_second * (data.length / _air.bytesPerSecond));
    _freeAt = other._freeAt = end;
    final copy = Uint8List.fromList(data);
    await Future<void>.delayed(end.difference(now));
    if (_air.breaksAfter case final bytes? when !link.isLost) {
      if (_air.random.nextDouble() < data.length / bytes) {
        _air._lose(link);
      }
    }
    if (link.isLost) return;
    other._tell(PeerWrote(link.nameOfOther(other), copy));
  }
}

class _Link {
  _Link(this.a, this.b, this.addressOfB, this.addressOfA);

  /// This one asked.
  final AirRadio a;
  final AirRadio b;
  final String addressOfA;
  final String addressOfB;
  final accepted = <AirRadio>{};
  final hasLeft = <AirRadio>{};
  bool isOpen = false;
  bool isLost = false;

  bool isOf(AirRadio radio) => radio == a || radio == b;
  bool isBetween(AirRadio one, AirRadio two) => isOf(one) && isOf(two);
  AirRadio other(AirRadio radio) => radio == a ? b : a;
  String nameOfOther(AirRadio radio) => radio == a ? addressOfB : addressOfA;

  void tellEnd(AirRadio radio) {
    if (hasLeft.contains(radio)) return;
    hasLeft.add(radio);
    final peer = nameOfOther(radio);
    radio._tell(isOpen ? PeerLeft(peer) : ConnectionFailed(peer));
  }
}

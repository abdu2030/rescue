import 'dart:async';
import 'dart:math';

import 'package:rescue_mesh_transport/mesh_transport.dart';

/// Decides during one search which phones this one is connected to.
///
/// Every connection costs battery and radio time, so there are never more than
/// [most]. The other phones wait, and the one that waits longest is next.
class PhoneLinks {
  PhoneLinks({
    required MeshTransport transport,
    required String name,
    required void Function() onChange,
  }) : _transport = transport,
       _name = name,
       _onChange = onChange;

  static const most = 3;

  /// The phone with the smaller name waits, so that both do not ask at once. It
  /// asks after this time, because the other one may not have found it.
  static const patience = Duration(seconds: 10);

  /// A phone that never answers must not keep a place.
  static const answerLimit = Duration(seconds: 30);

  /// Also the pause after a phone left. Its old address stays known for almost a
  /// minute. An attempt there blocks the radio for 10 seconds and more, also for
  /// phones that are really here. A phone that comes back has a new address.
  static const longestPause = Duration(minutes: 1);

  final MeshTransport _transport;
  final String _name;
  final void Function() _onChange;

  /// By name, because one phone can have several addresses. The one that waits
  /// longest first.
  final _phones = <String, _Phone>{};

  int get connected => _count(_Link.connected);

  /// Phones that were found, but not connected yet.
  int get waiting => _phones.values
      .where((phone) => phone.isFound && phone.link != _Link.connected)
      .length;

  int _count(_Link link) =>
      _phones.values.where((phone) => phone.link == link).length;

  bool get _hasPlace => connected + _count(_Link.asking) < most;

  void handle(PeerEvent event) {
    final peer = event.peer;
    switch (event) {
      case PeerFound(:final name):
        final phone = _phones[name] ??= _Phone(name);
        // Found once more at the same place, it keeps its turn.
        if (phone.foundAt != peer && phone.link == _Link.none) {
          _plan(phone, _isFirst(name) ? Duration.zero : patience);
        }
        phone.foundAt = peer;
      case PeerLost():
        final phone = _where((phone) => phone.foundAt == peer);
        if (phone == null) return;
        phone.foundAt = null;
        if (phone.link == _Link.none) _forget(phone);
      case PeerAsks(:final name):
        _answer(peer, name);
      case PeerConnected():
        final phone = _linkedAt(peer);
        if (phone?.link != _Link.asking) {
          // Too late: another phone may have its place.
          unawaited(_transport.disconnect(peer));
          return;
        }
        phone!
          ..link = _Link.connected
          ..failures = 0
          ..timer?.cancel();
      case ConnectionFailed():
        // A phone that was turned away for lack of a place keeps its turn.
        final phone = _linkedAt(peer);
        if (phone?.link != _Link.asking) return;
        phone!.failures++;
        _end(phone, patience * pow(2, min(phone.failures, 10)));
      case PeerLeft():
        final phone = _linkedAt(peer);
        if (phone == null) return;
        _end(phone, longestPause);
    }
    _askNext();
    _onChange();
  }

  void dispose() {
    for (final phone in _phones.values) {
      phone.timer?.cancel();
    }
    _phones.clear();
  }

  /// Both phones compare the same two names, so they always agree.
  bool _isFirst(String name) => _name.compareTo(name) > 0;

  _Phone? _where(bool Function(_Phone phone) test) =>
      _phones.values.where(test).firstOrNull;

  _Phone? _linkedAt(String peer) => _where((phone) => phone.linkedAt == peer);

  void _answer(String peer, String name) {
    final phone = _phones[name] ?? _Phone(name);
    final canAccept = switch (phone.link) {
      _Link.none => _hasPlace,
      // Its answer, or both asked at the same moment. Then only one of the two
      // attempts may go on, and it must be the same one on both phones.
      _Link.asking => phone.linkedAt == peer || !_isFirst(name),
      _Link.connected => false,
    };
    if (!canAccept) {
      unawaited(_transport.reject(peer));
      return;
    }
    final before = phone.linkedAt;
    if (before != null && before != peer) {
      unawaited(_transport.disconnect(before));
    }
    _phones[name] = phone;
    _startAsking(phone, peer);
    unawaited(_transport.accept(peer));
  }

  /// One after the other, because the radio makes only one attempt at a time. A
  /// phone that never failed goes first: the others may not be here any more.
  void _askNext() {
    if (!_hasPlace || _count(_Link.asking) > 0) return;
    _Phone? next;
    for (final phone in _phones.values) {
      if (!phone.isFound || !phone.isDue || phone.link != _Link.none) continue;
      if (next == null || phone.failures < next.failures) next = phone;
    }
    if (next == null) return;
    final peer = next.foundAt!;
    _startAsking(next, peer);
    unawaited(_transport.connect(peer));
  }

  void _startAsking(_Phone phone, String peer) {
    phone
      ..link = _Link.asking
      ..linkedAt = peer
      ..isDue = false
      ..timer?.cancel()
      ..timer = Timer(answerLimit, () {
        unawaited(_transport.disconnect(peer));
        handle(ConnectionFailed(peer));
      });
  }

  void _plan(_Phone phone, Duration pause) {
    phone.timer?.cancel();
    if (pause == Duration.zero) {
      phone.isDue = true;
      return;
    }
    phone.timer = Timer(pause, () {
      phone.isDue = true;
      _askNext();
      _onChange();
    });
  }

  /// The phone goes to the end of the queue.
  void _end(_Phone phone, Duration pause) {
    _forget(phone);
    phone
      ..link = _Link.none
      ..linkedAt = null
      ..isDue = false;
    if (!phone.isFound) return;
    _phones[phone.name] = phone;
    _plan(phone, pause < longestPause ? pause : longestPause);
  }

  void _forget(_Phone phone) {
    phone.timer?.cancel();
    _phones.remove(phone.name);
  }
}

enum _Link { none, asking, connected }

class _Phone {
  _Phone(this.name);

  final String name;

  /// Where it can be asked. Null while it cannot be found.
  String? foundAt;

  /// True when it may be asked as soon as there is a place.
  bool isDue = false;
  _Link link = _Link.none;

  /// The address of the attempt or the connection.
  String? linkedAt;
  int failures = 0;

  /// The next attempt, or the end of the current one.
  Timer? timer;

  bool get isFound => foundAt != null;
}

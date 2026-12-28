import 'dart:async';
import 'dart:math';

import '../../../core/protocol/inventory_message.dart';
import 'known_phones.dart';
import 'message_stock.dart';
import 'phone_handshake.dart';
import 'phone_talk.dart';

/// Finds out which messages this phone and one other phone are missing.
///
/// Each phone offers what it may give, and looks through the list of the other
/// one. A message never changes: a correction is a message of its own. So what
/// is newer there is simply missing here.
class MessageExchange {
  /// [fingerprint] is the one of the conversation with [phone].
  MessageExchange(ProvenPhone phone, {required List<int> fingerprint})
    : _phone = phone,
      _fingerprint = fingerprint {
    // Nobody listens yet.
    _broken.future.ignore();
  }

  /// At the same time. A phone that asked for more could not store it.
  static const mostAsked = 200;

  final ProvenPhone _phone;
  final List<int> _fingerprint;
  final _broken = Completer<void>();

  /// By key and number of the message, because an id takes time to calculate.
  final _ids = <(String, String), String>{};

  /// What this phone can give, in the order of its list. It only grows, so that
  /// a place in it always means the same.
  final _offered = <String, StockItem>{};
  String? _digest;
  String _parts = '';

  /// Those of the other phone, once it told them. See [partsOfIds].
  String? _otherParts;

  /// How much of the list the other phone has seen.
  int _shown = 0;
  final _wanted = <String>{};

  /// Everything that is on this phone.
  Set<String> _here = const {};

  /// The list of the other phone: how long it is, and how much of it this phone
  /// knows.
  int _length = 0;
  int _known = 0;

  /// The place from which this phone wants to see it now.
  int? _showing;
  bool _hasToldParts = false;

  /// In the order of that list.
  final _missing = <String>{};
  final _asked = <String>{};

  /// What the other phone can give and this phone does not have.
  int get missing => _missing.length;

  /// What the other phone asked for, the most important first.
  List<StockItem> get wanted => [
    for (final MapEntry(key: id, value: item) in _offered.entries)
      if (_wanted.contains(id)) item,
  ];

  /// Ends with a [RefusedException] when the connection ends, or when the other
  /// phone says what no phone would say. Call [update] first.
  Future<void> listen() async {
    try {
      await Future.any([_hearAll(), _broken.future]);
    } on FormatException {
      throw const RefusedException(Refusal.otherVersion);
    } on Object catch (error) {
      throw RefusedException.after(error);
    }
  }

  /// Tells what is on this phone now. Again after a change, and when another
  /// message may leave.
  void update(List<StockItem> stock, {required DateTime now}) {
    _here = {for (final item in stock) _idOf(item)};
    final before = _offered.length;
    for (final item in stock) {
      if (_mayGive(item, now)) _offered.putIfAbsent(_idOf(item), () => item);
    }
    if (_offered.length > before) {
      _parts = partsOfIds(_offered.keys);
      _tell(
        OfferMessage(
          count: _offered.length,
          digest: _digest = digestOfIds(_offered.keys),
        ),
      );
    }
    _missing.removeAll(_here);
    _asked.removeAll(_here);
    _ask();
  }

  Future<void> _hearAll() async {
    while (true) {
      final text = await _phone.talk.hear(longest: InventoryMessage.maxBytes);
      switch (InventoryMessage.decode(text)) {
        case OfferMessage(:final count, :final digest):
          if (count <= _length) throw const FormatException('Nothing new.');
          _length = count;
          if (digest == _digest) _known = count;
        case ShowMessage(:final from, :final parts):
          // Every place only once, or it could keep this phone busy.
          if (from < _shown || from >= _offered.length) {
            throw const FormatException('No such place.');
          }
          _otherParts = parts ?? _otherParts;
          final list = _listFrom(from);
          _shown = list.to;
          _tell(list);
        case ListMessage(:final from, :final to, :final ids):
          if (from != _showing ||
              to <= from ||
              to > _length ||
              ids.length > to - from) {
            throw const FormatException('Nobody asked for this list.');
          }
          _showing = null;
          _known = max(_known, to);
          _missing.addAll(ids.where((id) => !_here.contains(id)));
        case AskMessage(:final ids):
          if (!ids.every(_offered.containsKey)) {
            throw const FormatException('Nobody offered that.');
          }
          _wanted.addAll(ids);
        case null:
          // A later version may say more.
          break;
      }
      _ask();
    }
  }

  ListMessage _listFrom(int from) {
    final ids = <String>[];
    var to = from;
    for (final id in _offered.keys.skip(from)) {
      if (ids.length == InventoryMessage.mostIds) break;
      to++;
      if (!hasSamePart(id, _parts, _otherParts)) ids.add(id);
    }
    return ListMessage(from: from, to: to, ids: ids);
  }

  /// Asks for what is missing, and then for more of the list.
  void _ask() {
    final ids = _missing
        .where((id) => !_asked.contains(id))
        .take(mostAsked - _asked.length)
        .toList();
    if (ids.isNotEmpty) {
      _asked.addAll(ids);
      _tell(AskMessage(ids));
    }
    if (_showing != null || _known >= _length || _missing.length >= mostAsked) {
      return;
    }
    // They are worth it when the list needs more than one message.
    final tellsParts =
        !_hasToldParts &&
        _offered.isNotEmpty &&
        _length - _known > InventoryMessage.mostIds;
    _hasToldParts |= tellsParts;
    _showing = _known;
    _tell(ShowMessage(_known, parts: tellsParts ? _parts : null));
  }

  void _tell(InventoryMessage message) => unawaited(
    _phone.talk
        .tell(message.encode())
        .then<void>(
          (_) {},
          onError: (Object error) {
            if (!_broken.isCompleted) _broken.completeError(error);
          },
        ),
  );

  bool _mayGive(StockItem item, DateTime now) {
    final other = _phone.capabilities;
    return !(item.leavesAt?.isAfter(now) ?? true) &&
        other.takes.contains(item.payloadType) &&
        other.messageVersions.contains(item.schemaVersion) &&
        item.bytes <= other.maxMessageBytes;
  }

  String _idOf(StockItem item) =>
      _ids[(item.keyId, item.messageId)] ??= shortIdOf(
        fingerprint: _fingerprint,
        keyId: item.keyId,
        messageId: item.messageId,
      );
}

/// The exchanges with all phones that are connected now.
class MessageExchanges {
  MessageExchanges({
    required Future<MessageStock> Function() openStock,
    required DateTime Function() clock,
  }) : _openStock = openStock,
       _clock = clock;

  /// Several changes in this time lead to one look at the storage.
  static const _gathering = Duration(milliseconds: 100);

  final Future<MessageStock> Function() _openStock;
  final DateTime Function() _clock;
  final _running = <MessageExchange>{};

  MessageStock? _stock;
  StreamSubscription<void>? _changes;

  Timer? _changed;

  /// Until another message may leave.
  Timer? _waiting;
  Future<void>? _updating;
  bool _isStale = false;
  bool _isDisposed = false;

  /// What this phone stores for others. Nothing while its storage does not work.
  Future<Set<String>> takes() async {
    try {
      return (await _open()).takes;
    } on Object {
      return const {};
    }
  }

  /// Ends with a [RefusedException], see [MessageExchange.listen].
  Future<void> run(ProvenPhone phone) async {
    final MessageExchange exchange;
    try {
      exchange = MessageExchange(
        phone,
        fingerprint: await phone.talk.fingerprint,
      );
    } on Object catch (error) {
      throw RefusedException.after(error);
    }
    _running.add(exchange);
    try {
      // Without storage the connection stays. The next change of a message, or
      // the next phone, tries again.
      await _update();
      await exchange.listen();
    } finally {
      _running.remove(exchange);
    }
  }

  void dispose() {
    _isDisposed = true;
    _changed?.cancel();
    _waiting?.cancel();
    unawaited(_changes?.cancel());
  }

  Future<MessageStock> _open() async {
    final stock = _stock ??= await _openStock();
    if (!_isDisposed) {
      _changes ??= stock.changes.listen((_) => _onChange());
    }
    return stock;
  }

  void _onChange() {
    if (_running.isEmpty) return;
    _changed ??= Timer(_gathering, () {
      _changed = null;
      unawaited(_update());
    });
  }

  Future<void> _update() {
    _isStale = true;
    return _updating ??= _updateAll();
  }

  Future<void> _updateAll() async {
    await null;
    while (_isStale && _running.isNotEmpty && !_isDisposed) {
      _isStale = false;
      final stock = await _load();
      if (stock == null) continue;
      for (final exchange in _running.toList()) {
        exchange.update(stock, now: _clock());
      }
    }
    _updating = null;
  }

  /// Null when the storage cannot be read.
  Future<List<StockItem>?> _load() async {
    final List<StockItem> stock;
    try {
      stock = await (await _open()).load();
    } on Object {
      return null;
    }
    _waiting?.cancel();
    final now = _clock();
    final waits = [
      for (final item in stock)
        if (item.leavesAt case final time? when time.isAfter(now))
          time.difference(now),
    ];
    if (waits.isNotEmpty && !_isDisposed) {
      _waiting = Timer(
        waits.reduce((a, b) => a < b ? a : b),
        () => unawaited(_update()),
      );
    }
    return stock;
  }
}

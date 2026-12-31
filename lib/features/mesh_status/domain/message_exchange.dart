import 'dart:async';
import 'dart:math';

import '../../../core/device/supply_level.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/inventory_message.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/protocol/receipt_state.dart';
import '../../../core/protocol/refusal_pauses.dart';
import 'fair_share.dart';
import 'file_exchange.dart';
import 'file_stock.dart';
import 'known_phones.dart';
import 'message_stock.dart';
import 'phone_handshake.dart';
import 'phone_talk.dart';

/// Finds out which messages this phone and one other phone are missing, and
/// hands them over.
///
/// Each phone offers what it may give, and looks through the list of the other
/// one. A message never changes: a correction is a message of its own. So what
/// is newer there is simply missing here.
///
/// Each phone gives one message and waits for the answer before the next one. So
/// a new SOS never waits behind a long queue, and a phone is never flooded.
///
/// Photos and recordings use the time in which no message waits, see
/// [FileExchange].
class MessageExchange {
  /// [fingerprint] is the one of the conversation with [phone]. [limit],
  /// [pauses], and [files] outlast it.
  MessageExchange(
    ProvenPhone phone, {
    required List<int> fingerprint,
    required Future<MessageStock> Function() openStock,
    required DateTime Function() clock,
    HandoverLimit? limit,
    RefusalPauses? pauses,
    FileSharing? files,
  }) : _phone = phone,
       _fingerprint = fingerprint,
       _openStock = openStock,
       _clock = clock,
       _limit = limit ?? HandoverLimit(),
       _pauses = pauses ?? RefusalPauses() {
    // Nobody listens yet.
    _broken.future.ignore();
    if (files == null) return;
    _files = FileExchange(
      phone,
      sharing: files,
      idOf: (name) => _idOf(name.keyId, name.messageId),
      tell: (text) => _tellBytes(text, isAboutFiles: true),
      isFree: () => !_isBusy,
    );
  }

  /// How many it asks for at the same time, without the urgent ones.
  static const mostAsked = HandoverLimit.perMinute - HandoverLimit.forUrgent;

  /// The largest report needs about 5 seconds over the radio, and more when
  /// other phones use it too.
  static const answerLimit = Duration(seconds: 40);

  /// The other phone needs less to ask for a new SOS.
  static const _patience = Duration(seconds: 3);

  /// So long, files wait on all connections for a new critical report. Otherwise
  /// one phone that never ends could stop them for good.
  static const _longestRush = Duration(seconds: 10);

  final ProvenPhone _phone;
  final List<int> _fingerprint;
  final Future<MessageStock> Function() _openStock;
  final DateTime Function() _clock;
  final HandoverLimit _limit;
  final RefusalPauses _pauses;
  final _broken = Completer<void>();
  FileExchange? _files;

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

  /// The ones that it named as new and critical. The later it did so, the higher
  /// the number.
  final _announced = <String, int>{};

  /// Everything that is on this phone, the most important first.
  Map<String, StockItem> _here = const {};

  /// When [_here] was read.
  late DateTime _seenAt;

  /// The message that the other phone gets now, once it left the storage.
  ({String id, StockItem item, SignedMessage? message})? _giving;
  Timer? _silence;
  bool _hasEnded = false;

  /// The list of the other phone: how long it is, and how much of it this phone
  /// knows.
  int _length = 0;
  int _known = 0;

  /// The place from which this phone wants to see it now.
  int? _showing;
  bool _hasToldParts = false;

  /// The urgent ones, and then in the order of that list.
  var _missing = <String>{};
  final _urgent = <String>{};

  /// Given in this conversation, whether it was stored or not.
  final _done = <String>{};

  /// Until this phone may ask for more.
  Timer? _pause;

  /// Asked for and not given yet.
  final _expected = <String>{};

  /// Asked for, and then a third phone was faster. One of them may be on its way
  /// already.
  final _skipped = <String>{};

  /// While a message is checked and stored.
  bool _isTaking = false;

  /// Runs after this phone named a new critical report, until the other one
  /// asks for it.
  Timer? _urgentNews;

  /// Runs after one of both phones named a new critical report.
  Timer? _rush;

  /// Whether that report is still on its way.
  bool get _isRushing =>
      (_rush?.isActive ?? false) &&
      ((_urgentNews?.isActive ?? false) ||
          _expected.any(_urgent.contains) ||
          _wanted.any((id) => _announced.containsKey(id) && _mayGiveNow(id)));

  /// Whether a message is on its way, in either direction, or waits for that.
  /// Before this phone has seen the list, it does not know what to ask for.
  bool get _isBusy =>
      _giving != null ||
      _showing != null ||
      _isTaking ||
      (_urgentNews?.isActive ?? false) ||
      _wanted.any(_mayGiveNow);

  /// What the other phone can give and this phone does not have.
  int get missing => _missing.length;

  /// What the other phone asked for and did not get yet, in the order in which
  /// it gets them.
  List<StockItem> get wanted => [
    for (final id in _wanted.where(_mayGiveNow).toList()..sort(_byTurn))
      _here[id]!,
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
    } finally {
      _hasEnded = true;
      _silence?.cancel();
      _pause?.cancel();
      _urgentNews?.cancel();
      _rush?.cancel();
      _files?.close();
      if (_giving case (message: _?, :final item, id: _)) {
        await _lost(item);
      }
    }
  }

  /// Tells what is on this phone now. Again after a change, and when another
  /// message may leave.
  void update(List<StockItem> stock) {
    _seenAt = _clock();
    _here = {for (final item in stock) _idOf(item.keyId, item.messageId): item};
    final before = _offered.length;
    final urgent = <String>[];
    for (final MapEntry(key: id, value: item) in _here.entries) {
      if (_offered.containsKey(id) || !_mayGive(item)) continue;
      _offered[id] = item;
      // The news about a report must not overtake it, or take its place here.
      if (item.priority == MessagePriority.critical && _stepOf(item) == 0) {
        urgent.add(id);
      }
    }
    if (_offered.length > before) {
      // The newest ones are the last ones of the same priority.
      final first = urgent.reversed.take(HandoverLimit.forUrgent).toList();
      final latest = _announced.length + 1;
      _announced.addAll({for (final id in first) id: latest});
      if (first.isNotEmpty) {
        _urgentNews?.cancel();
        _urgentNews = Timer(_patience, () => _goOn());
        _hurry();
      }
      _parts = partsOfIds(_offered.keys);
      _tell(
        OfferMessage(
          count: _offered.length,
          digest: _digest = digestOfIds(_offered.keys),
          first: first,
        ),
      );
    }
    _missing.removeWhere((id) => !_isMissing(id));
    _skip([
      for (final id in _expected)
        if (!_isMissing(id)) id,
    ]);
    _ask();
    _giveNext();
  }

  void _hurry() {
    _rush?.cancel();
    _rush = Timer(_longestRush, () => _goOn());
  }

  /// Files may go on when no message waits.
  void _goOn() {
    if (!_isRushing) _rush?.cancel();
    _files?.proceed();
  }

  /// Tells which files are on this phone now.
  void updateFiles(List<FileItem> files) => _files?.update(files);

  /// The other phone can go on with something that no third one has given yet.
  void _skip(List<String> ids) {
    _expected.removeAll(ids);
    _skipped.addAll(ids);
    _inParts(ids, SkipMessage.new);
  }

  void _inParts(
    List<String> ids,
    InventoryMessage Function(List<String> ids) say,
  ) {
    for (var i = 0; i < ids.length; i += InventoryMessage.mostIds) {
      _tell(say(ids.sublist(i, min(i + InventoryMessage.mostIds, ids.length))));
    }
  }

  Future<void> _hearAll() async {
    while (true) {
      final text = await _phone.talk.hear(longest: maxPackedBytes);
      _files?.heard();
      _phone.talk.isAboutFiles = text.firstOrNull == FilePart.start;
      if (_phone.talk.isAboutFiles) {
        _files?.hearPart(FilePart.decode(text));
        _goOn();
        continue;
      }
      if (text.firstOrNull == compactStart) {
        _hearMessage(text);
        continue;
      }
      switch (InventoryMessage.decode(text)) {
        case final FilesMessage message:
          _hearAboutFiles((files) => files.hearFiles(message));
          continue;
        case final FetchMessage message:
          _hearAboutFiles((files) => files.hearFetch(message));
          continue;
        case final WaitMessage message:
          _hearAboutFiles((files) => files.hearWait(message));
          continue;
        case OfferMessage(:final count, :final digest, :final first):
          if (count - _length < max(1, first.length)) {
            throw const FormatException('Nothing new.');
          }
          _length = count;
          if (digest == _digest) _known = count;
          final urgent = first.where(_isMissing).toList();
          if (urgent.isNotEmpty) _hurry();
          _urgent.addAll(urgent);
          _missing = {...urgent, ..._missing};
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
          _missing.addAll(ids.where(_isMissing));
        case AskMessage(:final ids):
          if (!ids.every(_offered.containsKey)) {
            throw const FormatException('Nobody offered that.');
          }
          _urgentNews?.cancel();
          _wanted.addAll(ids);
          _giveNext();
        case SkipMessage(:final ids):
          if (!ids.every(_offered.containsKey)) {
            throw const FormatException('Nobody offered that.');
          }
          _wanted.removeAll(ids);
        case final AnswerMessage answer:
          await _hearAnswer(answer);
        case null:
          // A later version may say more.
          break;
      }
      _ask();
      _goOn();
    }
  }

  void _hearAboutFiles(void Function(FileExchange files) hear) {
    _phone.talk.isAboutFiles = true;
    final files = _files;
    if (files == null) return;
    hear(files);
    files.proceed();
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

  /// Also when this phone has only a copy that may not travel on.
  bool _isMissing(String id) {
    if (_done.contains(id)) return false;
    final item = _here[id];
    return item == null ||
        item.isSpent &&
            !_pauses.contains(item, deviceId: _deviceId, now: _seenAt);
  }

  /// Asks for what is missing, and then for more of the list.
  void _ask() {
    if (_hasEnded) return;
    final now = _clock();
    final ids = <String>[];
    var mustPause = false;
    for (final id in _missing.where((id) => !_expected.contains(id))) {
      final left = _limit.left(now) - _expected.length - ids.length;
      mustPause = left <= (_urgent.contains(id) ? 0 : HandoverLimit.forUrgent);
      if (mustPause) break;
      ids.add(id);
    }
    _inParts(ids, AskMessage.new);
    _expected.addAll(ids);
    _pause?.cancel();
    if (mustPause && !_limit.isUnused(now)) {
      _pause = Timer(_limit.pause(now), _ask);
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

  void _giveNext() {
    if (_giving != null) return;
    final ids = _wanted.where(_mayGiveNow).toList();
    if (ids.isEmpty) return;
    final id = ids.reduce((a, b) => _byTurn(a, b) < 0 ? a : b);
    final item = _here[id]!;
    _giving = (id: id, item: item, message: null);
    unawaited(_give(id, item));
  }

  /// The newest critical reports first, then by priority, and a report before its
  /// files and before the news that one arrived. The rest is in the order of the
  /// ids, which is another one in each conversation. So phones that give the same
  /// messages to one phone do not all begin with the same one.
  int _byTurn(String a, String b) {
    final difference = _rankOf(a) - _rankOf(b);
    return difference != 0 ? difference : a.compareTo(b);
  }

  int _rankOf(String id) {
    if (_announced[id] case final latest?) return -latest;
    final item = _here[id]!;
    return item.priority.index * 3 + _stepOf(item);
  }

  /// 0 for a report, 1 for the description of its file, and 2 for a receipt. A
  /// later one helps only a phone that has the earlier ones.
  static int _stepOf(StockItem item) =>
      const [
        PayloadType.attachmentAdded,
        PayloadType.messageReceipt,
      ].indexOf(item.payloadType) +
      1;

  Future<void> _give(String id, StockItem item) async {
    final SignedMessage? message;
    final List<int> packed;
    try {
      message = await (await _openStock()).give(item);
      packed = message == null ? const [] : encodeCompact(message);
    } on Object {
      // Only this message has a problem.
      return _finish(id);
    }
    if (message == null) return _finish(id);
    if (_hasEnded) return _lost(item);
    _giving = (id: id, item: item, message: message);
    _silence = Timer(
      answerLimit,
      () => _break(const RefusedException(Refusal.silent)),
    );
    _tellBytes(packed);
  }

  void _finish(String id) {
    _silence?.cancel();
    _wanted.remove(id);
    _giving = null;
    _giveNext();
    _goOn();
  }

  Future<void> _hearAnswer(AnswerMessage answer) async {
    final giving = _giving;
    final message = giving?.message;
    if (giving == null ||
        message == null ||
        (answer.id ?? giving.id) != giving.id) {
      throw const FormatException('Nobody gave that.');
    }
    final receipt = switch (answer.receipt) {
      final packed? => decodeCompact(packed),
      null => null,
    };
    // Before the storage is asked, so that the end of the connection does not
    // count as a failure any more.
    if (!answer.isHere) {
      _pauses.add(
        keyId: giving.item.keyId,
        messageId: giving.item.messageId,
        deviceId: _deviceId,
        now: _clock(),
      );
    }
    _finish(giving.id);
    await _quietly(
      (stock) => answer.isHere
          ? stock.wasTaken(message, receipt: receipt, deviceId: _deviceId)
          : stock.wasNotTaken(giving.item, PassOnFailure.refusedByPhone),
    );
  }

  Future<void> _lost(StockItem item) => _quietly(
    (stock) => stock.wasNotTaken(item, PassOnFailure.connectionLost),
  );

  void _hearMessage(List<int> text) {
    const notNow = FormatException('Nobody asked for that now.');
    final now = _clock();
    if (_isTaking ||
        _expected.isEmpty && _skipped.isEmpty ||
        _limit.isBroken(now)) {
      throw notNow;
    }
    _limit.count(now);
    final SignedMessage message;
    try {
      message = decodeCompact(text);
    } on Object {
      // Nobody knows which one it is. So this phone does not ask for it again,
      // and it uses up one place.
      unawaited(_quietly((stock) => stock.gotUnreadable()));
      return _tell(const AnswerMessage.unreadable());
    }
    final (:envelope, payload: _) = message;
    final id = _idOf(envelope.signature.keyId, envelope.messageId);
    if (!_expected.remove(id) && !_skipped.remove(id)) throw notNow;
    _isTaking = true;
    // It goes on listening, so that it hears of a new SOS meanwhile.
    unawaited(_take(id, message));
  }

  /// One message with a mistake does not end the connection. Otherwise somebody
  /// could keep two honest phones apart with a message that only one of them
  /// accepts.
  Future<void> _take(String id, SignedMessage message) async {
    var isHere = false;
    SignedMessage? receipt;
    await _quietly(
      (stock) async => (:isHere, :receipt) = await stock.take(message),
    );
    _isTaking = false;
    final envelope = message.envelope;
    if (envelope.isSpent) {
      // The next copy of this phone could not travel on either.
      _pauses.add(
        keyId: envelope.signature.keyId,
        messageId: envelope.messageId,
        deviceId: _deviceId,
        now: _clock(),
      );
    }
    _done.add(id);
    _missing.remove(id);
    _tell(
      AnswerMessage(
        id,
        isHere: isHere,
        receipt: switch (receipt) {
          final receipt? => encodeCompact(receipt),
          null => null,
        },
      ),
    );
    _ask();
    _goOn();
  }

  /// A storage that does not work must not end the connection.
  Future<void> _quietly(Future<void> Function(MessageStock stock) use) async {
    try {
      await use(await _openStock());
    } on Object {
      return;
    }
  }

  void _tell(InventoryMessage message) => _tellBytes(message.encode());

  void _tellBytes(List<int> text, {bool isAboutFiles = false}) {
    _phone.talk.isAboutFiles = isAboutFiles;
    unawaited(_phone.talk.tell(text).then<void>((_) {}, onError: _break));
  }

  void _break(Object error) {
    if (!_broken.isCompleted) _broken.completeError(error);
  }

  String get _deviceId => _phone.device.deviceId;

  bool _mayGiveNow(String id) => switch (_here[id]) {
    final item? => _mayGive(item),
    null => false,
  };

  bool _mayGive(StockItem item) {
    final other = _phone.capabilities;
    final isAlmostEmpty = {
      _phone.ownBattery,
      other.battery,
      other.space,
    }.contains(SupplyLevel.critical);
    return !(item.leavesAt?.isAfter(_seenAt) ?? true) &&
        (item.onlyFor ?? _deviceId) == _deviceId &&
        (item.travelsAlways || !isAlmostEmpty) &&
        !_pauses.contains(item, deviceId: _deviceId, now: _seenAt) &&
        other.takes.contains(item.payloadType) &&
        other.messageVersions.contains(item.schemaVersion) &&
        item.bytes <= other.maxMessageBytes;
  }

  String _idOf(String keyId, String messageId) => _ids[(keyId, messageId)] ??=
      shortIdOf(fingerprint: _fingerprint, keyId: keyId, messageId: messageId);
}

/// The exchanges with all phones that are connected now.
class MessageExchanges {
  MessageExchanges({
    required Future<MessageStock> Function() openStock,
    required DateTime Function() clock,
    Future<Supplies> Function()? readSupplies,
  }) : _openStock = openStock,
       _clock = clock,
       _readSupplies = readSupplies;

  /// How often this phone looks whether it has enough battery and space for
  /// files.
  static const _supplyTime = Duration(seconds: 30);

  /// Several changes in this time lead to one look at the storage.
  static const _gathering = Duration(milliseconds: 100);

  final Future<MessageStock> Function() _openStock;
  final DateTime Function() _clock;
  final Future<Supplies> Function()? _readSupplies;
  final _running = <MessageExchange>{};
  final _pauses = RefusalPauses();
  late final _sharing = FileSharing(
    openStock: () async => (await _open()).files,
    readAgain: _updateFiles,
    onFree: () {
      for (final exchange in _running.toList()) {
        exchange._files?.proceed();
      }
    },
    isHeld: () => _running.any((exchange) => exchange._isRushing),
    clock: _clock,
  );

  /// By device. Another random name does not help.
  final _limits = <String, HandoverLimit>{};

  MessageStock? _stock;
  StreamSubscription<void>? _changes;

  Timer? _changed;

  /// Until another message may leave.
  Timer? _waiting;
  Future<void>? _updating;
  bool _isStale = false;

  /// The same for files.
  Future<void>? _updatingFiles;
  bool _areFilesStale = false;
  Timer? _supplyCheck;
  bool _isDisposed = false;

  /// What this phone stores for others. Nothing while its storage does not work.
  Future<Set<String>> takes() async {
    try {
      return await (await _open()).takes();
    } on Object {
      return const {};
    }
  }

  /// Ends with a [RefusedException], see [MessageExchange.listen].
  Future<void> run(ProvenPhone phone) async {
    _limits.removeWhere((_, limit) => limit.isUnused(_clock()));
    final deviceId = phone.device.deviceId;
    final limit = _limits[deviceId] ?? HandoverLimit();
    final MessageExchange exchange;
    try {
      exchange = MessageExchange(
        phone,
        fingerprint: await phone.talk.fingerprint,
        openStock: _open,
        clock: _clock,
        limit: limit,
        pauses: _pauses,
        files: _sharing,
      );
    } on Object catch (error) {
      throw RefusedException.after(error);
    }
    _running.add(exchange);
    _supplyCheck ??= Timer.periodic(
      _supplyTime,
      (_) => unawaited(_checkSupplies()),
    );
    try {
      // Without storage the connection stays. The next change of a message, or
      // the next phone, tries again.
      await _update();
      await exchange.listen();
    } finally {
      _running.remove(exchange);
      _limits[deviceId] = limit;
      if (_running.isEmpty) {
        _supplyCheck?.cancel();
        _supplyCheck = null;
        _sharing.supplies = null;
      }
    }
  }

  void dispose() {
    _isDisposed = true;
    _changed?.cancel();
    _waiting?.cancel();
    _supplyCheck?.cancel();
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
        exchange.update(stock);
      }
      // An SOS must not wait for it.
      unawaited(_updateFiles());
    }
    _updating = null;
  }

  Future<void> _updateFiles() {
    _areFilesStale = true;
    return _updatingFiles ??= _updateAllFiles();
  }

  Future<void> _updateAllFiles() async {
    await null;
    while (_areFilesStale && _running.isNotEmpty && !_isDisposed) {
      _areFilesStale = false;
      if (_sharing.supplies == null) await _askSupplies();
      final List<FileItem> files;
      try {
        files = await (await _open()).files.load();
      } on Object {
        // The next change tries again.
        continue;
      }
      for (final exchange in _running.toList()) {
        exchange.updateFiles(files);
      }
    }
    _updatingFiles = null;
  }

  Future<void> _askSupplies() async {
    try {
      _sharing.supplies = await _readSupplies?.call();
    } on Object {
      // Files wait, and messages do not need it.
      _sharing.supplies = null;
    }
  }

  Future<void> _checkSupplies() async {
    final before = (_sharing.mayGive, _sharing.mayTake);
    await _askSupplies();
    if (before != (_sharing.mayGive, _sharing.mayTake)) await _updateFiles();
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

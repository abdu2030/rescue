import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/device/supply_level.dart';
import '../../../core/protocol/attached_file.dart';
import '../../../core/protocol/inventory_message.dart';
import '../../../core/protocol/refusal_pauses.dart';
import 'file_stock.dart';
import 'phone_handshake.dart';

/// How much battery and space this phone has now. Null when it does not say.
typedef Supplies = ({SupplyLevel? battery, SupplyLevel? space});

/// What the conversations with all phones share about files.
class FileSharing {
  FileSharing({
    required Future<FileStock> Function() openStock,
    required Future<void> Function() readAgain,
    required void Function() onFree,
    required bool Function() isHeld,
    required DateTime Function() clock,
  }) : _openStock = openStock,
       _readAgain = readAgain,
       _onFree = onFree,
       _isHeld = isHeld,
       _clock = clock;

  final Future<FileStock> Function() _openStock;

  /// Another piece is here. Ends after every conversation knows it.
  final Future<void> Function() _readAgain;

  /// Another conversation may go on with a file.
  final void Function() _onFree;

  /// Whether a new critical report is on its way, with any phone.
  final bool Function() _isHeld;
  final DateTime Function() _clock;

  /// All connections use the same radio. When every one of them had a part in
  /// it, a new SOS would wait behind all of these.
  final _asking = _Turn(const Duration(seconds: 2));
  final _giving = _Turn(FileExchange._slow * 2);

  /// Those that stopped because of [_isHeld].
  final _held = <FileExchange>{};
  final _pauses = RefusalPauses();

  /// Files of which a piece is on its way to this phone.
  final _claimed = <(String, String)>{};

  /// So many pieces that somebody began may wait in the memory.
  static const _mostBegun = 3;

  /// What came of a piece before the connection ended. People often meet for
  /// less time than a piece needs over Bluetooth. The next phone goes on there.
  /// Nobody has checked it yet, that happens once the piece is complete.
  final _begun = <(String, String), ({int piece, BytesBuilder data})>{};

  /// Null until the phone was asked. Files wait until then.
  Supplies? supplies;

  /// Below 20 %, a phone no longer passes photos and videos on (MESH-007).
  bool get mayGive => _isEnough(supplies?.battery);

  /// Files of others also need space.
  bool get mayTake => mayGive && _isEnough(supplies?.space);

  bool _isEnough(SupplyLevel? level) =>
      supplies != null && (level ?? SupplyLevel.enough) == SupplyLevel.enough;

  void _goOn() {
    if (_held.isEmpty || _isHeld()) return;
    final held = _held.toList();
    _held.clear();
    for (final exchange in held) {
      exchange.proceed();
    }
  }

  void _keepBegun(FileItem file, BytesBuilder data) {
    if (data.isEmpty) return;
    if (_begun.length == _mostBegun) _begun.remove(_begun.keys.first);
    _begun[(file.keyId, file.messageId)] = (piece: file.pieces, data: data);
  }

  BytesBuilder _takeBegun(FileItem file) {
    final begun = _begun.remove((file.keyId, file.messageId));
    return begun != null && begun.piece == file.pieces
        ? begun.data
        : BytesBuilder(copy: false);
  }
}

/// One conversation after the other.
class _Turn {
  _Turn(this._limit);

  /// Then the next one goes on, also when the last one does not know yet whether
  /// its part arrived.
  final Duration _limit;
  final _waiting = <FileExchange>{};
  FileExchange? _holder;
  Timer? _timer;

  /// Otherwise it is called again when it can have it.
  bool take(FileExchange exchange) {
    if (_holder != null && _holder != exchange) {
      _waiting.add(exchange);
      return false;
    }
    _waiting.remove(exchange);
    _holder = exchange;
    _timer?.cancel();
    _timer = Timer(_limit, () => end(exchange));
    return true;
  }

  void end(FileExchange exchange) {
    if (_holder != exchange) return;
    _holder = null;
    _timer?.cancel();
    for (final next in _waiting.toList()) {
      if (_holder != null) return;
      _waiting.remove(next);
      next.proceed();
    }
  }
}

/// Gives the photos and recordings of reports to one other phone, and takes
/// those that this phone is missing.
///
/// Each phone tells how many pieces it has of which file. The one that misses
/// some asks for a small part, gets it, and asks for the next one. So nothing
/// large ever waits in the radio, and a new SOS passes a video at once. A phone
/// that cannot go on simply stops asking.
class FileExchange {
  FileExchange(
    ProvenPhone phone, {
    required FileSharing sharing,
    required String Function(NamedMessage name) idOf,
    required void Function(List<int> text) tell,
    required bool Function() isFree,
  }) : _phone = phone,
       _sharing = sharing,
       _idOf = idOf,
       _tell = tell,
       _isFree = isFree;

  /// The radio got a part faster than [_fast]: the next one is twice as large.
  /// Slower than [_slow]: half as large. A new SOS waits for one or two parts,
  /// and must be on its way after 2 seconds (MESH-002).
  static const _fast = Duration(milliseconds: 250);
  static const _slow = Duration(milliseconds: 600);
  static const _smallestPart = 1024;

  /// Then the other phone is busy, or the answer was lost.
  static const answerLimit = Duration(seconds: 40);

  /// After so many damaged pieces, this phone asks another one.
  static const _mostDamaged = 3;

  /// Of these many files, a phone says what it has.
  static const _mostTold = 500;

  /// What another phone may name while files come and go. Strangers must not fill
  /// the memory.
  static const _mostHeard = 5000;

  /// How often one phone may get the same file in one conversation. Pieces can
  /// be damaged, but nobody may empty the battery of this phone.
  static const _mostTimes = _mostDamaged + 1;

  final ProvenPhone _phone;
  final FileSharing _sharing;
  final String Function(NamedMessage name) _idOf;
  final void Function(List<int> text) _tell;

  /// Whether no message waits in this conversation. Messages always go first.
  final bool Function() _isFree;

  /// Everything that this phone has or wants, the most important first.
  Map<String, FileItem> _files = const {};

  /// How many pieces of each file this phone said that it has.
  final _told = <String, int>{};

  /// The same of the other phone.
  final _theirs = <String, int>{};

  /// What the other phone asked for and did not get yet.
  FetchMessage? _wanted;
  bool _isReading = false;

  /// How many bytes of each file it got.
  final _given = <String, int>{};

  /// The piece that this phone gets now.
  _Fetching? _fetching;
  int _partBytes = _smallestPart;

  /// Asked for, and not needed any more. It may be on its way.
  final _late = <(String, int)>{};
  final _damaged = <String, int>{};
  bool _hasEnded = false;

  String get _deviceId => _phone.device.deviceId;

  /// Tells which files are here now. Again after a change, and when the battery
  /// or the space changed.
  void update(List<FileItem> files) {
    if (_hasEnded) return;
    _files = {for (final file in files) _idOf(file): file};
    if (_phone.capabilities.maxChunkBytes >= AttachedFile.pieceBytes) {
      _tellPieces();
    }
    if (_fetching case final fetching?
        when !_files.containsKey(fetching.id) && !fetching.isStoring) {
      _stopFetching();
    }
    proceed();
  }

  void _tellPieces() {
    final news = <String, int>{};
    for (final MapEntry(key: id, value: file) in _files.entries.take(
      _mostTold,
    )) {
      final pieces = _sharing.mayGive ? file.pieces : 0;
      if ((_told[id] ?? 0) != pieces) news[id] = pieces;
    }
    for (final id in _told.keys) {
      if (!_files.containsKey(id) && _told[id] != 0) news[id] = 0;
    }
    _told.addAll(news);
    final ids = news.keys.toList();
    for (var i = 0; i < ids.length; i += InventoryMessage.mostIds) {
      _tell(
        FilesMessage({
          for (final id in ids.skip(i).take(InventoryMessage.mostIds))
            id: news[id]!,
        }).encode(),
      );
    }
  }

  void hearFiles(FilesMessage message) {
    _theirs.addAll(message.pieces);
    if (_theirs.length > _mostHeard) {
      throw const FormatException('No phone has so many files.');
    }
  }

  void hearFetch(FetchMessage message) {
    if (!_told.containsKey(message.id) ||
        message.length > FilePart.mostBytes ||
        message.from ~/ AttachedFile.pieceBytes !=
            (message.from + message.length - 1) ~/ AttachedFile.pieceBytes) {
      throw const FormatException('Nobody offered that.');
    }
    _wanted = message;
    // It asks only when it has the last part.
    _sharing._giving.end(this);
  }

  void hearWait(WaitMessage message) {
    if (_fetching?.id == message.id) _stopFetching(isAnswered: true);
    // Until the other phone says again that it has it.
    _theirs.remove(message.id);
  }

  void hearPart(FilePart part) {
    final fetching = _fetching;
    if (fetching == null ||
        fetching.asked == 0 ||
        fetching.id != part.id ||
        fetching.from != part.from) {
      if (_late.remove((part.id, part.from))) return;
      throw const FormatException('Nobody asked for that part.');
    }
    if (part.data.length != fetching.asked) {
      throw const FormatException('That is not what this phone asked for.');
    }
    final time = _sharing._clock().difference(fetching.askedAt);
    if (time < _fast) _partBytes = min(_partBytes * 2, FilePart.mostBytes);
    if (time > _slow) _partBytes = max(_partBytes ~/ 2, _smallestPart);
    fetching
      ..data.add(part.data)
      ..asked = 0
      ..silence?.cancel();
    // Otherwise it goes on when no message waits.
    if (fetching.data.length == fetching.length) {
      fetching.isStoring = true;
      unawaited(_store(fetching));
    }
    _sharing._asking.end(this);
  }

  /// The other phone said something, so it is still there.
  void heard() {
    if (_fetching case final fetching? when fetching.asked > 0) {
      _listenTo(fetching);
    }
  }

  /// Goes on with what waited for something else.
  void proceed() {
    _sharing._goOn();
    if (_hasEnded || !_isFree()) return;
    if (_sharing._isHeld()) {
      _sharing._held.add(this);
      return;
    }
    if (_wanted case final wanted?
        when !_isReading && _sharing._giving.take(this)) {
      _isReading = true;
      unawaited(_give(wanted));
    }
    if (_fetching case final fetching?) {
      if (fetching.asked == 0 && !fetching.isStoring) _ask(fetching);
    } else {
      _fetchNext();
    }
  }

  void close() {
    _hasEnded = true;
    _stopFetching();
    _sharing
      .._giving.end(this)
      .._goOn();
  }

  Future<void> _give(FetchMessage wanted) async {
    final file = _files[wanted.id];
    final given = _given[wanted.id] ?? 0;
    // What has begun may end, so that the piece was not for nothing.
    final mayGive =
        _sharing.mayGive || wanted.from % AttachedFile.pieceBytes != 0;
    Uint8List? data;
    final hadEnough = file != null && given >= file.bytes * _mostTimes;
    if (file != null && mayGive && !hadEnough) {
      try {
        data = await (await _sharing._openStock()).read(
          file,
          from: wanted.from,
          length: wanted.length,
        );
      } on Object {
        // The other phone hears that it cannot get it now.
      }
    }
    _isReading = false;
    if (_hasEnded) return;
    // Meanwhile something more important came, or another question.
    if (!_isFree() || _sharing._isHeld() || !identical(_wanted, wanted)) {
      _sharing._giving.end(this);
      return proceed();
    }
    _wanted = null;
    if (data == null) {
      // It is told again once that is over.
      if (!hadEnough) _told[wanted.id] = 0;
      _tell(WaitMessage(wanted.id).encode());
      _sharing._giving.end(this);
    } else {
      _given[wanted.id] = given + data.length;
      _tell(FilePart(id: wanted.id, from: wanted.from, data: data).encode());
    }
    proceed();
  }

  void _fetchNext() {
    if (!_sharing.mayTake) return;
    final now = _sharing._clock();
    for (final MapEntry(key: id, value: file) in _files.entries) {
      if (file.isComplete ||
          (_theirs[id] ?? 0) <= file.pieces ||
          _sharing._pauses.contains(file, deviceId: _deviceId, now: now) ||
          !_sharing._claimed.add((file.keyId, file.messageId))) {
        continue;
      }
      return _ask(
        _fetching = _Fetching(id, file, data: _sharing._takeBegun(file)),
      );
    }
  }

  void _ask(_Fetching fetching) {
    if (!_sharing._asking.take(this)) return;
    fetching.asked = min(_partBytes, fetching.length - fetching.data.length);
    _tell(
      FetchMessage(
        fetching.id,
        from: fetching.from,
        length: fetching.asked,
      ).encode(),
    );
    fetching.askedAt = _sharing._clock();
    _listenTo(fetching);
  }

  void _listenTo(_Fetching fetching) {
    fetching.silence?.cancel();
    fetching.silence = Timer(answerLimit, () {
      _pause(fetching.file);
      _stopFetching();
    });
  }

  Future<void> _store(_Fetching fetching) async {
    final file = fetching.file;
    StoredPiece result;
    try {
      result = await (await _sharing._openStock()).add(
        file,
        piece: file.pieces,
        data: fetching.data.takeBytes(),
      );
    } on Object {
      result = StoredPiece.notKept;
    }
    final damaged = result == StoredPiece.damaged
        ? _damaged[fetching.id] = (_damaged[fetching.id] ?? 0) + 1
        : 0;
    if (result == StoredPiece.notKept || damaged >= _mostDamaged) {
      _damaged.remove(fetching.id);
      _pause(file);
    }
    // Until then nobody else asks for the same piece again.
    await _sharing._readAgain();
    _fetching = null;
    _release(file);
  }

  void _release(FileItem file) {
    _sharing._claimed.remove((file.keyId, file.messageId));
    _sharing._onFree();
  }

  /// This phone does not ask the other one for this file for a while.
  void _pause(FileItem file) => _sharing._pauses.add(
    keyId: file.keyId,
    messageId: file.messageId,
    deviceId: _deviceId,
    now: _sharing._clock(),
  );

  void _stopFetching({bool isAnswered = false}) {
    final fetching = _fetching;
    if (fetching == null) return;
    fetching.silence?.cancel();
    if (fetching.isStoring) return;
    if (fetching.asked > 0 && !isAnswered) {
      _late.add((fetching.id, fetching.from));
    }
    _sharing._keepBegun(fetching.file, fetching.data);
    _fetching = null;
    _release(fetching.file);
    _sharing._asking.end(this);
  }
}

/// One piece on its way to this phone.
class _Fetching {
  _Fetching(this.id, this.file, {required this.data});

  final String id;

  /// As it was before this piece.
  final FileItem file;
  final BytesBuilder data;
  late DateTime askedAt;

  /// The length of the part that is on its way. 0 when there is none.
  int asked = 0;
  Timer? silence;

  /// All of it is here, and is checked and stored.
  bool isStoring = false;

  int get _start => file.pieces * AttachedFile.pieceBytes;

  /// Of the piece.
  int get length => min(AttachedFile.pieceBytes, file.bytes - _start);

  /// Where the next part begins in the file.
  int get from => _start + data.length;
}

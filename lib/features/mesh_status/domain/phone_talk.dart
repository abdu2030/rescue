import 'dart:async';
import 'dart:typed_data';

import 'package:rescue_mesh_transport/secure_session.dart';

import 'known_phones.dart';

class RefusedException implements Exception {
  const RefusedException(this.reason);

  /// Why a conversation ended with [error].
  RefusedException.after(Object error)
    : reason = switch (error) {
        RefusedException(:final reason) => reason,
        SessionBrokenException() => Refusal.notProven,
        _ => Refusal.failed,
      };

  final Refusal reason;
}

/// What another phone sent and nobody has read yet.
class FrameQueue {
  /// More than a phone needs that waits for its answers. Without a limit,
  /// another phone could fill the memory of this one.
  static const mostUnread = 256 * 1024;

  /// An empty message needs memory too.
  static const _overhead = 64;

  final _frames = StreamController<Uint8List>();
  late final _reader = StreamIterator(_frames.stream);
  int _unread = 0;

  void add(Uint8List frame) {
    if (_frames.isClosed) return;
    _unread += frame.length + _overhead;
    if (_unread <= mostUnread) {
      _frames.add(frame);
      return;
    }
    _frames.addError(const RefusedException(Refusal.notProven));
    close();
  }

  /// Throws a [RefusedException] when nothing comes any more.
  Future<Uint8List> next() async {
    if (!await _reader.moveNext()) {
      throw const RefusedException(Refusal.silent);
    }
    final frame = _reader.current;
    _unread -= frame.length + _overhead;
    return frame;
  }

  void close() => unawaited(_frames.close());
}

/// One conversation with another phone, from the first message on.
class PhoneTalk {
  PhoneTalk({
    required SecureSession session,
    required FrameQueue frames,
    required Future<void> Function(Uint8List frame) send,
  }) : _session = session,
       _frames = frames,
       _send = send;

  /// The first byte of everything that is sent.
  static const version = 1;

  /// What the encryption adds to a text, and more.
  static const _overhead = 128;

  /// The radio needs a moment to pass on the last words.
  static const _farewell = Duration(seconds: 1);

  final SecureSession _session;
  final FrameQueue _frames;
  final Future<void> Function(Uint8List frame) _send;
  Future<void> _last = Future.value();

  /// Whether the last words were about a photo or recording only. Then this
  /// conversation is the first one that ends when another phone needs the place,
  /// because the file goes on later where it stopped.
  bool isAboutFiles = false;

  Uint8List get ownKey => _session.ownKey;

  Future<Uint8List> get otherKey async => (await _session.facts()).otherKey!;

  /// Different for each conversation, and known to these two phones only.
  Future<Uint8List> get fingerprint async =>
      (await _session.facts()).fingerprint!;

  /// One after the other, because the other phone reads only in this order.
  Future<void> tell(List<int> text) {
    final telling = _last.then(
      (_) async =>
          _send(Uint8List.fromList([version, ...await _session.write(text)])),
    );
    _last = telling.then<void>((_) {}, onError: (_) {});
    return telling;
  }

  /// The next text of at most [longest] bytes. The length is checked before
  /// anything is unpacked.
  Future<Uint8List> hear({required int longest}) async {
    final frame = await _frames.next();
    if (frame.isEmpty || frame.length > longest + _overhead) {
      throw const RefusedException(Refusal.notProven);
    }
    if (frame.first != version) {
      // A single byte is already the answer to such a message.
      if (frame.length > 1) {
        await _send(Uint8List.fromList(const [version]));
        await sayFarewell();
      }
      throw const RefusedException(Refusal.otherVersion);
    }
    return _session.read(frame.sublist(1));
  }

  /// Wait for it before the connection ends, so that the other phone learns why.
  Future<void> sayFarewell() => Future.delayed(_farewell);

  void close() {
    _frames.close();
    unawaited(_session.close());
  }
}

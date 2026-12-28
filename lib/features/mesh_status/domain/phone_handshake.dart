import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:rescue_mesh_transport/secure_session.dart';

import '../../../core/identifiers/short_code.dart';
import '../../../core/protocol/phone_capabilities.dart';
import '../../../core/security/comparison_code.dart';
import '../../../core/security/device_identity.dart';
import '../../../core/security/session_proof.dart';
import 'known_phones.dart';

class RefusedException implements Exception {
  const RefusedException(this.reason);

  final Refusal reason;
}

/// A phone that proved which device it is, and the conversation with it.
class ProvenPhone {
  const ProvenPhone({
    required this.device,
    required this.code,
    required this.capabilities,
    required this.session,
  });

  final DeviceIdentity device;

  /// Six digits. The same on both phones, unless somebody is between them.
  final String code;

  /// What the phone said about itself.
  final PhoneCapabilities capabilities;
  final SecureSession session;

  /// Tells phones apart on the screen. It proves nothing.
  String get label => shortCodeFor(device.deviceId);
}

/// Agrees on secret keys with another phone, lets both prove which device they
/// are, and then lets them say what they can do. Nobody else can read that.
///
/// Built like the Noise handshake of libp2p, with the number comparison of
/// Bluetooth inside. `docs/protocol/peer-session-v1.md` describes it.
class PhoneHandshake {
  PhoneHandshake({
    required SecureSessions sessions,
    required SessionProver prover,
    required String network,
    required Future<bool> Function(String deviceId) isBlocked,
    required Future<PhoneCapabilities> Function() readCapabilities,
    DateTime Function() clock = DateTime.now,
    Random? random,
  }) : _sessions = sessions,
       _prover = prover,
       _network = network,
       _isBlocked = isBlocked,
       _readCapabilities = readCapabilities,
       _clock = clock,
       _random = random ?? Random.secure();

  /// The first byte of everything that is sent.
  static const version = 1;

  static const _numberLength = 32;
  static const _proofLength = SessionProver.length + _numberLength;

  /// The most that another phone needs to say until it is proven.
  static const messages = 3;

  /// More than the longest message. Checked before anything is unpacked.
  static const _longestFrame = 512;
  static const _longestCapabilities = PhoneCapabilities.maxBytes + 64;

  /// The radio needs a moment to pass on the last words.
  static const _farewell = Duration(seconds: 1);

  final SecureSessions _sessions;
  final SessionProver _prover;
  final String _network;
  final Future<bool> Function(String deviceId) _isBlocked;
  final Future<PhoneCapabilities> Function() _readCapabilities;
  final DateTime Function() _clock;
  final Random _random;

  /// Throws a [RefusedException] with the reason. Ends when [frames] ends.
  Future<ProvenPhone> run({
    required bool isFirst,
    required Stream<Uint8List> frames,
    required Future<void> Function(Uint8List frame) send,
  }) async {
    final SecureSession session;
    try {
      session = await _sessions.open(
        isFirst: isFirst,
        binding: utf8.encode('RescueMesh session $version, $_network'),
      );
    } on Object {
      throw const RefusedException(Refusal.failed);
    }
    try {
      return await _agree(
        session,
        isFirst: isFirst,
        frames: StreamIterator(frames),
        send: send,
      );
    } on Object catch (error) {
      unawaited(session.close());
      throw switch (error) {
        RefusedException() => error,
        SessionBrokenException() => const RefusedException(Refusal.notProven),
        _ => const RefusedException(Refusal.failed),
      };
    }
  }

  Future<ProvenPhone> _agree(
    SecureSession session, {
    required bool isFirst,
    required StreamIterator<Uint8List> frames,
    required Future<void> Function(Uint8List frame) send,
  }) async {
    Future<void> tell(List<int> text) async =>
        send(Uint8List.fromList([version, ...await session.write(text)]));

    Future<Uint8List> hearAny({int longest = _longestFrame}) async {
      if (!await frames.moveNext()) {
        throw const RefusedException(Refusal.silent);
      }
      final frame = frames.current;
      if (frame.isEmpty || frame.length > longest) {
        throw const RefusedException(Refusal.notProven);
      }
      if (frame.first != version) {
        // A single byte is already the answer to such a message.
        if (frame.length > 1) {
          await send(Uint8List.fromList(const [version]));
          await Future<void>.delayed(_farewell);
        }
        throw const RefusedException(Refusal.otherVersion);
      }
      return session.read(frame.sublist(1));
    }

    Future<Uint8List> hear(int length) async {
      final text = await hearAny();
      if (text.length != length) {
        throw const RefusedException(Refusal.notProven);
      }
      return text;
    }

    /// The device of the other phone, and its number or the promise of it.
    Future<(DeviceIdentity, Uint8List)> hearProof() async {
      final text = await hear(_proofLength);
      final device = await _prover.check(
        text.sublist(0, SessionProver.length),
        sessionKey: (await session.facts()).otherKey!,
        now: _clock(),
      );
      if (device == null) throw const RefusedException(Refusal.notProven);
      if (await _isBlocked(device.deviceId)) {
        throw const RefusedException(Refusal.blocked);
      }
      return (device, text.sublist(SessionProver.length));
    }

    final proof = await _prover.prove(session.ownKey);
    final number = [
      for (var i = 0; i < _numberLength; i++) _random.nextInt(256),
    ];
    final DeviceIdentity device;
    final Uint8List theirNumber;
    if (isFirst) {
      await tell(const []);
      final Uint8List promise;
      (device, promise) = await hearProof();
      await tell([...proof, ...number]);
      theirNumber = await hear(_numberLength);
      if (!_isSame(promiseOf(theirNumber), promise)) {
        throw const RefusedException(Refusal.notProven);
      }
    } else {
      await hear(0);
      await tell([...proof, ...promiseOf(number)]);
      (device, theirNumber) = await hearProof();
      await tell(number);
    }

    // Only now, because it says something about this phone (PEER-003).
    final own = await _readCapabilities();
    await tell(own.encode());
    final capabilities = _understand(
      await hearAny(longest: _longestCapabilities),
      own,
    );
    if (capabilities == null) {
      await Future<void>.delayed(_farewell);
      throw const RefusedException(Refusal.otherVersion);
    }
    return ProvenPhone(
      device: device,
      code: comparisonCodeFor(
        fingerprint: (await session.facts()).fingerprint!,
        firstNumber: isFirst ? number : theirNumber,
        secondNumber: isFirst ? theirNumber : number,
      ),
      capabilities: capabilities,
      session: session,
    );
  }

  /// Null when the phones could not read each other's messages. A proven phone
  /// that says something else has another version of the app.
  static PhoneCapabilities? _understand(Uint8List text, PhoneCapabilities own) {
    try {
      final other = PhoneCapabilities.decode(text);
      return other.understands(own) ? other : null;
    } on FormatException {
      return null;
    }
  }

  static bool _isSame(List<int> a, List<int> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);
}

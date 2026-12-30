import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:rescue_mesh_transport/secure_session.dart';

import '../../../core/identifiers/short_code.dart';
import '../../../core/device/supply_level.dart';
import '../../../core/protocol/phone_capabilities.dart';
import '../../../core/security/comparison_code.dart';
import '../../../core/security/device_identity.dart';
import '../../../core/security/session_proof.dart';
import 'known_phones.dart';
import 'phone_talk.dart';

/// A phone that proved which device it is, and the conversation with it.
class ProvenPhone {
  const ProvenPhone({
    required this.device,
    required this.code,
    required this.capabilities,
    required this.talk,
    this.ownBattery,
  });

  final DeviceIdentity device;

  /// Six digits. The same on both phones, unless somebody is between them.
  final String code;

  /// What the phone said about itself.
  final PhoneCapabilities capabilities;
  final PhoneTalk talk;

  /// Of this phone, when the conversation began. Null when it is not known.
  final SupplyLevel? ownBattery;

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

  static const _numberLength = 32;
  static const _proofLength = SessionProver.length + _numberLength;

  final SecureSessions _sessions;
  final SessionProver _prover;
  final String _network;
  final Future<bool> Function(String deviceId) _isBlocked;
  final Future<PhoneCapabilities> Function() _readCapabilities;
  final DateTime Function() _clock;
  final Random _random;

  /// Throws a [RefusedException] with the reason. Ends when [frames] end.
  Future<ProvenPhone> run({
    required bool isFirst,
    required FrameQueue frames,
    required Future<void> Function(Uint8List frame) send,
  }) async {
    final SecureSession session;
    try {
      session = await _sessions.open(
        isFirst: isFirst,
        binding: utf8.encode(
          'RescueMesh session ${PhoneTalk.version}, $_network',
        ),
      );
    } on Object {
      throw const RefusedException(Refusal.failed);
    }
    final talk = PhoneTalk(session: session, frames: frames, send: send);
    try {
      return await _agree(talk, isFirst: isFirst);
    } on Object catch (error) {
      talk.close();
      throw RefusedException.after(error);
    }
  }

  Future<ProvenPhone> _agree(PhoneTalk talk, {required bool isFirst}) async {
    Future<Uint8List> hear(int length) async {
      final text = await talk.hear(longest: length);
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
        sessionKey: await talk.otherKey,
        now: _clock(),
      );
      if (device == null) throw const RefusedException(Refusal.notProven);
      if (await _isBlocked(device.deviceId)) {
        throw const RefusedException(Refusal.blocked);
      }
      return (device, text.sublist(SessionProver.length));
    }

    final proof = await _prover.prove(talk.ownKey);
    final number = [
      for (var i = 0; i < _numberLength; i++) _random.nextInt(256),
    ];
    final DeviceIdentity device;
    final Uint8List theirNumber;
    if (isFirst) {
      await talk.tell(const []);
      final Uint8List promise;
      (device, promise) = await hearProof();
      await talk.tell([...proof, ...number]);
      theirNumber = await hear(_numberLength);
      if (!_isSame(promiseOf(theirNumber), promise)) {
        throw const RefusedException(Refusal.notProven);
      }
    } else {
      await hear(0);
      await talk.tell([...proof, ...promiseOf(number)]);
      (device, theirNumber) = await hearProof();
      await talk.tell(number);
    }

    // Only now, because it says something about this phone (PEER-003).
    final own = await _readCapabilities();
    await talk.tell(own.encode());
    final capabilities = _understand(
      await talk.hear(longest: PhoneCapabilities.maxBytes),
      own,
    );
    if (capabilities == null) {
      await talk.sayFarewell();
      throw const RefusedException(Refusal.otherVersion);
    }
    return ProvenPhone(
      device: device,
      code: comparisonCodeFor(
        fingerprint: await talk.fingerprint,
        firstNumber: isFirst ? number : theirNumber,
        secondNumber: isFirst ? theirNumber : number,
      ),
      capabilities: capabilities,
      talk: talk,
      ownBattery: own.battery,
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

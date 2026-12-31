import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:rescue/core/persistence/repositories.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/gateway_batch.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/session_proof.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue_device/device_reading.dart';

import 'fake_known_phones.dart';
import 'fake_phone_diagnostics.dart';
import 'fake_secure_sessions.dart';
import 'memory_device_identities.dart';
import 'nearby_controller.dart';
import 'open_sealed.dart';
import 'pretend_air.dart';
import 'signed_receipts.dart';
import 'stored_phone.dart';

/// A coordination centre behind the internet. It opens each report with its
/// secret key, stores it once, and signs that it is there.
class FieldCentre {
  FieldCentre._(this._keys, this._server, this.serverId, this.now);

  static Future<FieldCentre> create(DateTime Function() now) async {
    final server = OtherDevice(
      trustLevel: SenderTrustLevel.organisation,
      identities: MemoryDeviceIdentities(seed: 99),
    );
    return FieldCentre._(
      await TestCentre.create(),
      server,
      await server.id,
      now,
    );
  }

  final TestCentre _keys;
  final OtherDevice _server;
  final String serverId;
  final DateTime Function() now;

  /// What it can read, by the number of the message.
  final reports = <String, Map<String, Object?>>{};

  /// Over how many phones each one came first.
  final hops = <String, int>{};
  final _receipts = <String, SignedMessage>{};

  /// How many times a message came that was here already.
  int repeats = 0;

  /// So often the network breaks before the answer is back, from 0 to 1.
  double losesAnswers = 0;

  Future<List<SignedMessage?>> _take(GatewayBatch batch, Random random) async {
    final receipts = <SignedMessage>[];
    for (final text in batch.messages) {
      final message = decodeCompact(
        base64Url.decode(base64Url.normalize(text)),
      );
      final envelope = message.envelope;
      final id = envelope.messageId;
      if (!await hasValidSignature(envelope)) {
        throw StateError('A changed message came through.');
      }
      if (_receipts[id] case final before?) {
        repeats++;
        receipts.add(before);
        continue;
      }
      reports[id] = await _keys.open(message);
      hops[id] = envelope.hopsMade;
      final signed = await _server.receipt(
        ReceiptState.received,
        about: envelope,
        at: now(),
      );
      receipts.add(
        _receipts[id] = (
          envelope: MessageEnvelope.fromJson(signed.envelope),
          payload: signed.payload,
        ),
      );
    }
    if (random.nextDouble() < losesAnswers) {
      throw const ServerException(ServerProblem.noAnswer, mayHaveArrived: true);
    }
    return receipts;
  }
}

class _Internet implements CoordinationServer {
  _Internet(this._centre, this._random);

  final FieldCentre _centre;
  final Random _random;

  @override
  Future<List<SignedMessage?>> handOver(GatewayBatch batch) =>
      _centre._take(batch, _random);

  @override
  void close() {}
}

/// Offers only `lies`, again and again.
class FalseStock implements MessageStock {
  const FalseStock(this._real, this._lies);

  final MessageStock _real;
  final List<SignedMessage> _lies;

  @override
  Future<List<StockItem>> load() async => [
    for (final (:envelope, payload: _) in _lies)
      StockItem(
        keyId: envelope.signature.keyId,
        messageId: envelope.messageId,
        payloadType: envelope.payloadType,
        priority: MessagePriority.critical,
        schemaVersion: envelopeSchemaVersion,
        bytes: 1000,
        leavesAt: DateTime.utc(2026),
      ),
  ];

  @override
  Future<SignedMessage?> give(StockItem item) async =>
      _lies.firstWhere((lie) => lie.envelope.messageId == item.messageId);

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<Set<String>> takes() => _real.takes();

  @override
  Future<TakenMessage> take(SignedMessage message) => _real.take(message);

  @override
  Future<void> wasTaken(
    SignedMessage message, {
    required SignedMessage? receipt,
    required String deviceId,
  }) async {}

  @override
  Future<void> wasNotTaken(StockItem item, PassOnFailure reason) async {}

  @override
  Future<void> gotUnreadable() => _real.gotUnreadable();

  @override
  FileStock get files => _real.files;
}

/// A whole phone except for its screen: the real storage, the real search, and
/// the real upload.
class FieldPhone {
  FieldPhone(
    int seed, {
    required PretendAir air,
    required this.centre,
    required DateTime Function() clock,
    this.hasInternet = false,
    this.lies,
  }) : _random = Random(seed),
       radio = air.radio(),
       _air = air,
       stored = StoredPhone(
         seed,
         centreKey: centre._keys.key,
         clock: clock,
         provenTrustLevel: (deviceId) async => deviceId == centre.serverId
             ? SenderTrustLevel.organisation
             : SenderTrustLevel.guest,
       );

  final Random _random;
  final PretendAir _air;
  final FieldCentre centre;
  final AirRadio radio;
  final StoredPhone stored;
  final known = FakeKnownPhones();
  bool hasInternet;

  /// What a false phone gives instead of its real messages.
  final List<SignedMessage>? lies;
  NearbyPhonesController? nearby;
  ServerUploads? _uploads;
  final _openSos = <String>{};

  void open() {
    final sessions = FakeSecureSessions('${_random.nextInt(1 << 32)}');
    nearby =
        NearbyPhonesController(
            transport: radio,
            sessions: sessions,
            prover: SessionProver(stored.identities),
            openKnownPhones: () async => known,
            openStock: () async => switch (lies) {
              final lies? => FalseStock(stored.stock, lies),
              null => stored.stock,
            },
            readDevice: () async => readyDevice,
            network: 'test',
            notice: () => testNotice,
            clock: stored.clock,
            random: _random,
          )
          ..turn(isOn: true)
          ..hurry(isUrgent: _openSos.isNotEmpty)
          ..showApp(isVisible: true);
    final stock = StoredUploadStock(
      stored.database,
      inbox: stored.inbox,
      outgoing: stored.outgoing,
      clock: stored.clock,
    );
    _uploads = ServerUploads(
      openStock: () async => stock,
      server: _Internet(centre, _random),
      readInternet: () async =>
          hasInternet ? InternetAccess.working : InternetAccess.none,
      onChange: () {},
      clock: stored.clock,
      random: _random,
    )..turn(isOn: true);
  }

  /// The person closes the app, or Android does it.
  void close() {
    nearby?.dispose();
    _uploads?.dispose();
    nearby = null;
    _uploads = null;
    unawaited(radio.stopSearch());
    stored.restart();
  }

  /// As the app does it: the SOS waits 10 seconds, and the radio gets more power.
  Future<String> writeSos() async {
    final id = await stored.writeSos(holdFor: const Duration(seconds: 10));
    _openSos.add(id);
    nearby?.hurry(isUrgent: true);
    return id;
  }

  Future<void> cancelSos(String id) async {
    await stored.outbox.cancel(id, reason: .noLongerNeeded);
    _openSos.remove(id);
    nearby?.hurry(isUrgent: _openSos.isNotEmpty);
  }

  /// Whether it carries this message of another phone.
  Future<bool> has(StoredMessage message) async =>
      await stored.store.inbound(
        keyId: message.signatureKeyId,
        messageId: message.messageId,
      ) !=
      null;

  void bring(FieldPhone other) => _air.bring(radio, other.radio);

  bool isNear(FieldPhone other) => _air.areNear(radio, other.radio);

  void part(FieldPhone other) => _air.part(radio, other.radio);
}

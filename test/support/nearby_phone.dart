import 'dart:async';
import 'dart:math';

import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/session_proof.dart';
import 'package:rescue/features/mesh_status/domain/phone_handshake.dart';
import 'package:rescue/features/mesh_status/domain/phone_talk.dart';
import 'package:rescue_mesh_transport/mesh_transport.dart';

import 'fake_mesh_transport.dart';
import 'fake_secure_sessions.dart';
import 'memory_device_identities.dart';

/// Another phone nearby. It does the real handshake, without a radio.
class NearbyPhone {
  NearbyPhone(
    this.name, {
    int seed = 1,
    this.capabilities = const PhoneCapabilities.ofThisVersion(
      battery: SupplyLevel.enough,
      space: SupplyLevel.enough,
    ),
  }) : _random = Random(seed),
       identities = MemoryDeviceIdentities(seed: 1000 + seed);

  /// Its random name, and also its address.
  final String name;
  PhoneCapabilities capabilities;
  final Random _random;
  final DeviceIdentityRepository identities;

  Future<String> get deviceId async =>
      (await identities.loadOrCreate()).deviceId;

  /// Asks the phone with this [radio], which has to accept. Returns what this
  /// phone knows then, or null when it was turned away.
  Future<ProvenPhone?> connectTo(FakeMeshTransport radio) async {
    final heard = FrameQueue();
    radio
      ..phones[name] = heard.add
      ..tell(PeerAsks(name, name: name))
      ..tell(PeerConnected(name));
    final search = radio.searches.last;
    final handshake = PhoneHandshake(
      sessions: FakeSecureSessions(name),
      prover: SessionProver(identities),
      network: search.network,
      isBlocked: (_) async => false,
      readCapabilities: () async => capabilities,
      random: _random,
    );
    radio.onDisconnect[name] = heard.close;
    ProvenPhone? result;
    try {
      result = await handshake.run(
        isFirst: name.compareTo(search.name) > 0,
        frames: heard,
        send: (frame) async => radio.tell(PeerWrote(name, frame)),
      );
    } on RefusedException {
      radio.tell(PeerLeft(name));
    }
    // The other side has to read the last message.
    for (var i = 0; i < 50; i++) {
      await null;
    }
    return result;
  }
}

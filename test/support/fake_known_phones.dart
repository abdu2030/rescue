import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/features/mesh_status/mesh_status.dart';

class FakeKnownPhones implements KnownPhones {
  FakeKnownPhones([Map<String, PhoneTrust> trust = const {}])
    : trust = {...trust};

  final Map<String, PhoneTrust> trust;
  final withdrawn = <String>{};
  final seen = <String>[];
  final refusals = <Refusal>[];

  /// As if the storage was full.
  bool isBroken = false;

  static final _time = DateTime(2026, 12, 28, 11);

  @override
  Future<List<KnownPhone>> load() async => [
    for (final MapEntry(:key, :value) in trust.entries)
      KnownPhone(deviceId: key, trust: value, decidedAt: _time, seenAt: _time),
  ];

  @override
  Future<Set<String>> loadWithdrawn() async => {...withdrawn};

  @override
  Future<void> decide(DeviceIdentity device, PhoneTrust trust) async {
    if (isBroken) throw StateError('full');
    this.trust[device.deviceId] = trust;
  }

  @override
  Future<void> see(String deviceId) async => seen.add(deviceId);

  @override
  Future<void> forget(String deviceId) async => trust.remove(deviceId);

  @override
  Future<void> countRefusal(Refusal reason) async => refusals.add(reason);
}

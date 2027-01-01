import '../../../core/security/device_identity.dart';

/// Why a phone lost its connection before it could be used.
enum Refusal {
  /// It speaks another version of the session protocol.
  otherVersion,

  /// It could not prove which device it is, or somebody changed a message.
  notProven,

  /// This phone does not want to be connected to that device.
  blocked,

  /// It did not answer in time.
  silent,

  /// This phone could not protect the connection.
  failed,
}

/// What this phone decided about another device.
enum PhoneTrust {
  /// The person compared the codes, and they were the same.
  compared,

  /// The codes were different.
  blocked,
}

class KnownPhone {
  const KnownPhone({
    required this.deviceId,
    required this.trust,
    required this.decidedAt,
    required this.seenAt,
  });

  final String deviceId;
  final PhoneTrust trust;
  final DateTime decidedAt;

  /// When it was connected the last time.
  final DateTime seenAt;
}

/// The devices that this phone will recognise again.
abstract interface class KnownPhones {
  /// The one that was seen last comes first.
  Future<List<KnownPhone>> load();

  /// The devices that their organisations blocked. A person cannot undo it, and
  /// what they decided about the device themself does not count.
  Future<Set<String>> loadWithdrawn();

  Future<void> decide(DeviceIdentity device, PhoneTrust trust);

  /// Does nothing when the device is not known.
  Future<void> see(String deviceId);

  Future<void> forget(String deviceId);

  /// Remembers only how often it happened, never which phone it was.
  Future<void> countRefusal(Refusal reason);
}

/// What this phone still needs before it can reach phones nearby.
enum TransportState {
  /// Nothing.
  ready,

  /// The person has not allowed it. The app can ask.
  needsPermission,

  /// Android does not ask any more. Only the settings of the app help.
  permissionBlocked,
  bluetoothOff,

  /// This phone lacks a part that the transport is built on, or it is switched
  /// off or too old.
  missingService,
}

class TransportReading {
  const TransportReading({required this.state, this.asksForLocation = false});

  final TransportState state;

  /// Up to Android 12, Android calls this permission "location".
  final bool asksForLocation;
}

/// Whether the radio of this phone starts.
class RadioCheck {
  const RadioCheck.works() : problem = null;
  const RadioCheck.failed(int this.problem);

  /// The number that the transport gives the problem.
  final int? problem;

  bool get works => problem == null;
}

/// A way to reach phones nearby without internet.
///
/// The app knows only this contract. So another radio can replace the first one,
/// for example on phones without Google Play services.
abstract interface class MeshTransport {
  /// Never throws. Null when it is not known.
  Future<TransportReading?> read();

  /// Shows the question of Android, and returns what is true after it.
  Future<TransportReading?> askPermission();

  /// Shows the question of Android. The answer is in the next [read]. Returns
  /// false when this phone has no such question.
  Future<bool> askForBluetooth();

  /// Starts the radio for a moment and stops it again. Accepts no other phone,
  /// and says nothing about this one.
  Future<RadioCheck> checkRadio();
}

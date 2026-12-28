import 'package:rescue_mesh_transport/mesh_transport.dart';

/// A phone where the person allows everything, one question after the other.
class FakeMeshTransport implements MeshTransport {
  FakeMeshTransport({
    this.state = TransportState.needsPermission,
    this.asksForLocation = false,
    this.radio = const RadioCheck.works(),
  });

  /// Null when the phone does not say.
  TransportState? state;
  bool asksForLocation;
  RadioCheck radio;

  /// What is true after the person answered.
  TransportState afterPermission = TransportState.bluetoothOff;
  bool canAskForBluetooth = true;
  int questions = 0;
  int tests = 0;

  @override
  Future<TransportReading?> read() async => switch (state) {
    final state? => TransportReading(
      state: state,
      asksForLocation: asksForLocation,
    ),
    null => null,
  };

  @override
  Future<TransportReading?> askPermission() {
    questions++;
    state = afterPermission;
    return read();
  }

  @override
  Future<bool> askForBluetooth() async {
    if (canAskForBluetooth) state = TransportState.ready;
    return canAskForBluetooth;
  }

  @override
  Future<RadioCheck> checkRadio() async {
    tests++;
    return radio;
  }
}

import 'package:flutter/services.dart';

import 'mesh_transport.dart';

export 'mesh_transport.dart';

/// Nearby Connections of Google: Bluetooth and Wi-Fi, without internet.
class NearbyTransport implements MeshTransport {
  const NearbyTransport();

  static const _channel = MethodChannel('org.rescuemesh.transport');

  /// The number for "something went wrong" of Google Play services.
  static const _unknownProblem = 13;

  @override
  Future<TransportReading?> read() => _read('read');

  @override
  Future<TransportReading?> askPermission() => _read('askPermission');

  @override
  Future<bool> askForBluetooth() async {
    try {
      return await _channel.invokeMethod<bool>('askForBluetooth') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<RadioCheck> checkRadio() async {
    try {
      final problem = await _channel.invokeMethod<int>('checkRadio');
      return problem == null
          ? const RadioCheck.works()
          : RadioCheck.failed(problem);
    } on PlatformException {
      return const RadioCheck.failed(_unknownProblem);
    } on MissingPluginException {
      return const RadioCheck.failed(_unknownProblem);
    }
  }

  Future<TransportReading?> _read(String method) async {
    final Map<String, Object?>? values;
    try {
      values = await _channel.invokeMapMethod<String, Object?>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
    final state = TransportState.values.asNameMap()[values?['state']];
    if (state == null) return null;
    return TransportReading(
      state: state,
      asksForLocation: values?['asksForLocation'] as bool? ?? false,
    );
  }
}

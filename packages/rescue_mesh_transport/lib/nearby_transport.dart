import 'dart:async';

import 'package:flutter/services.dart';

import 'mesh_transport.dart';

export 'mesh_transport.dart';

/// Nearby Connections of Google: Bluetooth and Wi-Fi, without internet.
class NearbyTransport implements MeshTransport {
  const NearbyTransport();

  static const _channel = MethodChannel('org.rescuemesh.transport');

  /// The number for "something went wrong" of Google Play services.
  static const _unknownProblem = 13;

  static final _events = StreamController<TransportEvent>.broadcast(
    onListen: () => _channel.setMethodCallHandler(_onEvent),
  );

  static Future<void> _onEvent(MethodCall call) async {
    final peer = switch (call.arguments) {
      {'peer': final String peer} => peer,
      _ => '',
    };
    final event = switch (call.method) {
      'changed' => const TransportChanged(),
      'found' => PeerFound(peer, name: _text(call, 'name')),
      'lost' => PeerLost(peer),
      'asks' => PeerAsks(peer, name: _text(call, 'name')),
      'connected' => PeerConnected(peer),
      'failed' => ConnectionFailed(peer),
      'left' => PeerLeft(peer),
      'wrote' => PeerWrote(peer, (call.arguments as Map)['data'] as Uint8List),
      _ => null,
    };
    if (event != null) _events.add(event);
  }

  static String _text(MethodCall call, String key) =>
      (call.arguments as Map)[key] as String? ?? '';

  @override
  Stream<TransportEvent> get events => _events.stream;

  @override
  Future<TransportReading?> read() => _read('read');

  @override
  Future<TransportReading?> askPermission() => _read('askPermission');

  @override
  Future<bool> askForBluetooth() =>
      _call('askForBluetooth', false).then((it) => it ?? false);

  @override
  Future<int?> startSearch(SearchSettings settings) =>
      _call('startSearch', _unknownProblem, {
        'network': settings.network,
        'name': settings.name,
        'isLowPower': settings.isLowPower,
      });

  @override
  Future<void> stopSearch() => _call<void>('stopSearch', null);

  @override
  Future<void> connect(String peer) => _call<void>('connect', null, peer);

  @override
  Future<void> accept(String peer) => _call<void>('accept', null, peer);

  @override
  Future<void> reject(String peer) => _call<void>('reject', null, peer);

  @override
  Future<void> send(String peer, Uint8List data) =>
      _call<void>('send', null, {'peer': peer, 'data': data});

  @override
  Future<void> disconnect(String peer) => _call<void>('disconnect', null, peer);

  @override
  Future<bool> keepWorking(BackgroundNotice? notice) =>
      _call('keepWorking', false, switch (notice) {
        final notice? => {
          'channel': notice.channel,
          'title': notice.title,
          'text': notice.text,
        },
        null => null,
      }).then((it) => it ?? false);

  Future<T?> _call<T>(String method, T? otherwise, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return otherwise;
    } on MissingPluginException {
      return otherwise;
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

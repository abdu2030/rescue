import 'dart:async';
import 'dart:typed_data';

import 'package:rescue_mesh_transport/mesh_transport.dart';

/// A phone where the person allows everything, one question after the other.
/// Other phones appear only when a test says so.
class FakeMeshTransport implements MeshTransport {
  FakeMeshTransport({
    this.state = TransportState.needsPermission,
    this.asksForLocation = false,
    this.problem,
  });

  /// Null when the phone does not say.
  TransportState? state;
  bool asksForLocation;

  /// Why a search does not start.
  int? problem;

  /// What is true after the person answered.
  TransportState afterPermission = TransportState.bluetoothOff;
  bool canAskForBluetooth = true;
  bool canWorkInBackground = true;
  int questions = 0;

  /// Every search that was asked for, the last one last.
  final searches = <SearchSettings>[];
  bool isSearching = false;

  /// Holds back the start of a search until it completes.
  Completer<void>? starting;
  BackgroundNotice? notice;

  /// What the app asked the radio to do with other phones, such as "connect a".
  final calls = <String>[];

  /// Get what the app sends, by the address of the phone.
  final phones = <String, void Function(Uint8List data)>{};
  final onDisconnect = <String, void Function()>{};

  final _events = StreamController<TransportEvent>.broadcast(sync: true);

  void tell(TransportEvent event) => _events.add(event);

  void change(TransportState state) {
    this.state = state;
    tell(const TransportChanged());
  }

  @override
  Stream<TransportEvent> get events => _events.stream;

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
    if (canAskForBluetooth) change(TransportState.ready);
    return canAskForBluetooth;
  }

  @override
  Future<int?> startSearch(SearchSettings settings) async {
    searches.add(settings);
    isSearching = problem == null;
    await starting?.future;
    return problem;
  }

  @override
  Future<void> stopSearch() async {
    isSearching = false;
    if (!(starting?.isCompleted ?? true)) {
      problem = 13;
      starting!.complete();
    }
  }

  @override
  Future<void> connect(String peer) async => calls.add('connect $peer');

  @override
  Future<void> accept(String peer) async => calls.add('accept $peer');

  @override
  Future<void> reject(String peer) async => calls.add('reject $peer');

  @override
  Future<void> send(String peer, Uint8List data) async =>
      phones[peer]?.call(data);

  @override
  Future<void> disconnect(String peer) async {
    calls.add('disconnect $peer');
    onDisconnect[peer]?.call();
  }

  @override
  Future<bool> keepWorking(BackgroundNotice? notice) async {
    if (notice != null && !canWorkInBackground) return false;
    this.notice = notice;
    return true;
  }
}

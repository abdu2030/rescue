import 'package:flutter/foundation.dart';

enum InternetReachability { offline, limited, online }

enum MeshReachability { unavailable, searching, connected }

enum SyncActivity { idle, queued, running, blocked }

class FoundationStatusSnapshot {
  const FoundationStatusSnapshot({
    required this.internet,
    required this.mesh,
    required this.sync,
    required this.queuedOutboundCount,
    required this.lastUpdatedAt,
  });

  factory FoundationStatusSnapshot.initial(DateTime now) {
    return FoundationStatusSnapshot(
      internet: InternetReachability.offline,
      mesh: MeshReachability.searching,
      sync: SyncActivity.queued,
      queuedOutboundCount: 0,
      lastUpdatedAt: now.toUtc(),
    );
  }

  final InternetReachability internet;
  final MeshReachability mesh;
  final SyncActivity sync;
  final int queuedOutboundCount;
  final DateTime lastUpdatedAt;

  FoundationStatusSnapshot copyWith({
    InternetReachability? internet,
    MeshReachability? mesh,
    SyncActivity? sync,
    int? queuedOutboundCount,
    DateTime? lastUpdatedAt,
  }) {
    return FoundationStatusSnapshot(
      internet: internet ?? this.internet,
      mesh: mesh ?? this.mesh,
      sync: sync ?? this.sync,
      queuedOutboundCount: queuedOutboundCount ?? this.queuedOutboundCount,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }
}

class FoundationStatusController extends ChangeNotifier {
  FoundationStatusController({
    FoundationStatusSnapshot? initialSnapshot,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _snapshot =
           initialSnapshot ??
           FoundationStatusSnapshot.initial((clock ?? DateTime.now)());

  final DateTime Function() _clock;
  FoundationStatusSnapshot _snapshot;

  FoundationStatusSnapshot get snapshot => _snapshot;

  bool get hasAnyRoute =>
      _snapshot.internet == InternetReachability.online ||
      _snapshot.mesh == MeshReachability.connected;

  void update({
    InternetReachability? internet,
    MeshReachability? mesh,
    SyncActivity? sync,
    int? queuedOutboundCount,
  }) {
    _snapshot = _snapshot.copyWith(
      internet: internet,
      mesh: mesh,
      sync: sync,
      queuedOutboundCount: queuedOutboundCount,
      lastUpdatedAt: _clock().toUtc(),
    );
    notifyListeners();
  }
}

import 'package:flutter/foundation.dart';
import 'package:rescue_device/device_reading.dart';

import '../../features/diagnostics/diagnostics.dart';

enum InternetReachability { unknown, offline, limited, online }

enum MeshReachability { unavailable, searching, connected }

enum SyncActivity { unknown, idle, queued, running, blocked, incomplete }

class FoundationStatusSnapshot {
  const FoundationStatusSnapshot({
    required this.internet,
    required this.mesh,
    required this.sync,
    required this.queuedOutboundCount,
    required this.lastUpdatedAt,
    this.isSpaceLow = false,
  });

  /// Claims nothing before the first measurement. There is no radio yet, so the
  /// mesh stays unavailable.
  factory FoundationStatusSnapshot.initial(DateTime now) {
    return FoundationStatusSnapshot(
      internet: InternetReachability.unknown,
      mesh: MeshReachability.unavailable,
      sync: SyncActivity.unknown,
      queuedOutboundCount: 0,
      lastUpdatedAt: now.toUtc(),
    );
  }

  final InternetReachability internet;
  final MeshReachability mesh;
  final SyncActivity sync;
  final int queuedOutboundCount;
  final DateTime lastUpdatedAt;
  final bool isSpaceLow;

  FoundationStatusSnapshot copyWith({
    InternetReachability? internet,
    MeshReachability? mesh,
    SyncActivity? sync,
    int? queuedOutboundCount,
    DateTime? lastUpdatedAt,
    bool? isSpaceLow,
  }) {
    return FoundationStatusSnapshot(
      internet: internet ?? this.internet,
      mesh: mesh ?? this.mesh,
      sync: sync ?? this.sync,
      queuedOutboundCount: queuedOutboundCount ?? this.queuedOutboundCount,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      isSpaceLow: isSpaceLow ?? this.isSpaceLow,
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
    bool? isSpaceLow,
  }) {
    _snapshot = _snapshot.copyWith(
      internet: internet,
      mesh: mesh,
      sync: sync,
      queuedOutboundCount: queuedOutboundCount,
      lastUpdatedAt: _clock().toUtc(),
      isSpaceLow: isSpaceLow,
    );
    notifyListeners();
  }

  void showPhone(PhoneStatus status) => update(
    internet: switch (status.device.internet) {
      InternetAccess.working => InternetReachability.online,
      InternetAccess.unconfirmed => InternetReachability.limited,
      InternetAccess.none => InternetReachability.offline,
      null => InternetReachability.unknown,
    },
    sync: switch (status) {
      PhoneStatus(canSave: false) => SyncActivity.blocked,
      PhoneStatus(mayMissReports: true) => SyncActivity.incomplete,
      PhoneStatus(waitingReports: 0) => SyncActivity.idle,
      _ => SyncActivity.queued,
    },
    queuedOutboundCount: status.waitingReports,
    isSpaceLow: status.isSpaceLow,
  );
}

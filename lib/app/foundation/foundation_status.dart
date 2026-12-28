import 'package:flutter/foundation.dart';
import 'package:rescue_device/device_reading.dart';

import '../../features/diagnostics/diagnostics.dart';

enum InternetReachability { unknown, offline, limited, online }

enum SyncActivity { unknown, idle, queued, blocked, incomplete }

class FoundationStatusSnapshot {
  const FoundationStatusSnapshot({
    required this.internet,
    this.phonesNearby,
    required this.sync,
    required this.queuedOutboundCount,
    required this.lastUpdatedAt,
    this.isSpaceLow = false,
  });

  /// Claims nothing before the first measurement.
  factory FoundationStatusSnapshot.initial(DateTime now) {
    return FoundationStatusSnapshot(
      internet: InternetReachability.unknown,
      sync: SyncActivity.unknown,
      queuedOutboundCount: 0,
      lastUpdatedAt: now.toUtc(),
    );
  }

  final InternetReachability internet;

  /// Phones that this one is connected to. Null while it does not look for any.
  /// Then the app says nothing about them.
  final int? phonesNearby;
  final SyncActivity sync;
  final int queuedOutboundCount;
  final DateTime lastUpdatedAt;
  final bool isSpaceLow;

  FoundationStatusSnapshot copyWith({
    InternetReachability? internet,
    int? phonesNearby,
    SyncActivity? sync,
    int? queuedOutboundCount,
    DateTime? lastUpdatedAt,
    bool? isSpaceLow,
  }) {
    return FoundationStatusSnapshot(
      internet: internet ?? this.internet,
      phonesNearby: phonesNearby ?? this.phonesNearby,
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
      (_snapshot.phonesNearby ?? 0) > 0;

  void update({
    InternetReachability? internet,
    int? phonesNearby,
    SyncActivity? sync,
    int? queuedOutboundCount,
    bool? isSpaceLow,
  }) {
    _snapshot = _snapshot.copyWith(
      internet: internet,
      phonesNearby: phonesNearby,
      sync: sync,
      queuedOutboundCount: queuedOutboundCount,
      lastUpdatedAt: _clock().toUtc(),
      isSpaceLow: isSpaceLow,
    );
    notifyListeners();
  }

  /// Null when this phone stopped looking for others.
  void showNearby(int? phones) {
    if (_snapshot.phonesNearby == phones) return;
    _snapshot = FoundationStatusSnapshot(
      internet: _snapshot.internet,
      phonesNearby: phones,
      sync: _snapshot.sync,
      queuedOutboundCount: _snapshot.queuedOutboundCount,
      lastUpdatedAt: _clock().toUtc(),
      isSpaceLow: _snapshot.isSpaceLow,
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

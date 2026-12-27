import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/phone_status.dart';
import '../../domain/phone_diagnostics.dart';

/// The latest measurement of this phone, shared by the screens that show it.
class PhoneStatusController extends ChangeNotifier {
  PhoneStatusController(this.diagnostics);

  final PhoneDiagnostics diagnostics;
  PhoneStatus? _status;
  Future<void>? _reading;
  StreamSubscription<void>? _changes;
  bool _isStale = false;
  bool _isDisposed = false;

  /// Null until the first measurement is complete.
  PhoneStatus? get status => _status;

  Future<void> refresh() => _reading ??= _read();

  Future<void> _read() async {
    try {
      do {
        _isStale = false;
        final status = await diagnostics.read();
        if (_isDisposed) return;
        if (status.stored != null) {
          _changes ??= diagnostics.changes.listen((_) => _onChange());
        }
        _status = status;
        notifyListeners();
      } while (_isStale);
    } finally {
      // In the same step as the last check, so that no change is missed.
      _reading = null;
    }
  }

  /// The number of waiting reports must never be an old one. What changes during
  /// a measurement leads to one more.
  void _onChange() {
    _isStale = true;
    unawaited(refresh());
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_changes?.cancel());
    super.dispose();
  }
}

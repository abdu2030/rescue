import 'package:flutter/foundation.dart';

import '../../domain/entities/phone_status.dart';
import '../../domain/phone_diagnostics.dart';

/// The latest measurement of this phone, shared by the screens that show it.
class PhoneStatusController extends ChangeNotifier {
  PhoneStatusController(this.diagnostics);

  final PhoneDiagnostics diagnostics;
  PhoneStatus? _status;
  Future<void>? _reading;
  bool _isDisposed = false;

  /// Null until the first measurement is complete.
  PhoneStatus? get status => _status;

  Future<void> refresh() =>
      _reading ??= _read().whenComplete(() => _reading = null);

  Future<void> _read() async {
    final status = await diagnostics.read();
    if (_isDisposed) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

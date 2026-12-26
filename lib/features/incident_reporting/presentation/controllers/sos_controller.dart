import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/saved_incident.dart';
import '../../domain/incident_reporting_services.dart';

enum SosStage {
  saving,
  notSaved,

  /// Saved. It stays on this phone until the countdown ends.
  waiting,

  /// Saved, and it may be passed on when that is possible.
  ready,
  cancelled,
}

class SosController extends ChangeNotifier {
  SosController({
    required Future<IncidentReportingServices> Function() openServices,
    required String languageCode,
  }) : _openServices = openServices,
       _languageCode = languageCode;

  final Future<IncidentReportingServices> Function() _openServices;
  final String _languageCode;

  SosOutbox? _outbox;
  SavedIncident? _incident;
  SosStage _stage = SosStage.saving;
  Timer? _countdown;
  int _secondsLeft = 0;
  bool _isChanging = false;
  bool _cancelFailed = false;
  SosCancellation? _cancellation;
  bool _isDisposed = false;

  SosStage get stage => _stage;

  /// Set as soon as the SOS is stored.
  SavedIncident? get incident => _incident;
  int get secondsLeft => _secondsLeft;
  bool get isChanging => _isChanging;
  bool get cancelFailed => _cancelFailed;

  /// How the SOS was cancelled. Null until then.
  SosCancellation? get cancellation => _cancellation;

  /// Stores a new SOS. Called at once, and again when the person retries.
  Future<void> save() async {
    _cancelFailed = false;
    _cancellation = null;
    _set(SosStage.saving);
    try {
      final outbox = (await _openServices()).sos;
      if (outbox == null) throw StateError('Encrypted storage is unavailable.');
      final incident = await outbox.save(languageCode: _languageCode);
      _outbox = outbox;
      _incident = incident;
      _startCountdown(incident.passOnFrom.difference(incident.savedAt));
    } on Object {
      _set(SosStage.notSaved);
    }
  }

  Future<void> cancel() => _change((outbox, incidentId) async {
    try {
      _cancellation = await outbox.cancel(incidentId);
      _cancelFailed = false;
      _finish(SosStage.cancelled);
    } on Object {
      _cancelFailed = true;
    }
  });

  Future<void> passOnNow() => _change((outbox, incidentId) async {
    try {
      if (await outbox.passOnNow(incidentId)) _finish(SosStage.ready);
    } on Object {
      // The waiting time still ends by itself.
    }
  });

  @override
  void dispose() {
    _isDisposed = true;
    _countdown?.cancel();
    super.dispose();
  }

  Future<void> _change(
    Future<void> Function(SosOutbox outbox, String incidentId) action,
  ) async {
    final outbox = _outbox;
    final incident = _incident;
    if (outbox == null || incident == null || _isChanging) return;
    _isChanging = true;
    _set(_stage);
    await action(outbox, incident.incidentId);
    _isChanging = false;
    _set(_stage);
  }

  void _startCountdown(Duration wait) {
    if (_isDisposed) return;
    _secondsLeft = wait.inSeconds;
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      _secondsLeft--;
      if (_secondsLeft <= 0) _finish(SosStage.ready);
      _set(_stage);
    });
    _set(SosStage.waiting);
  }

  void _finish(SosStage stage) {
    _countdown?.cancel();
    _stage = stage;
  }

  void _set(SosStage stage) {
    _stage = stage;
    if (!_isDisposed) notifyListeners();
  }
}

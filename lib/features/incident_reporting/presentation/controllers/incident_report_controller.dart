import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/incident_report_draft.dart';
import '../../domain/incident_reporting_services.dart';

class IncidentReportController extends ChangeNotifier {
  IncidentReportController({
    required IncidentDraftAutosaveStore autosaveStore,
    DateTime Function()? clock,
  }) : _autosaveStore = autosaveStore,
       _clock = clock ?? DateTime.now {
    _draft =
        _autosaveStore.restoreDraft() ??
        IncidentReportDraft(reportedAt: _clock().toUtc());
  }

  final IncidentDraftAutosaveStore _autosaveStore;
  final DateTime Function() _clock;
  int _step = 0;
  bool _saveFailed = false;
  bool _isSubmitting = false;
  bool _isDisposed = false;
  late IncidentReportDraft _draft;

  int get step => _step;
  int get totalSteps => 5;
  IncidentReportDraft get draft => _draft;
  bool get isReviewStep => _step == totalSteps - 1;
  bool get hasAutosavedDraft => _autosaveStore.restoreDraft() != null;
  bool get isSubmitting => _isSubmitting;

  /// True when the latest details are not stored on this phone.
  bool get isUnsaved => _saveFailed || !_autosaveStore.isDurable;

  void selectType(String type) {
    _update(_draft.copyWith(type: type), nextStep: 1);
  }

  void updateDescription(String value) =>
      _update(_draft.copyWith(description: value));
  void updateLocationMode(String value) =>
      _update(_draft.copyWith(locationMode: value));
  void updateLocationSource(String value) =>
      _update(_draft.copyWith(locationSource: value));
  void updateLocationAccuracy(int value) =>
      _update(_draft.copyWith(locationAccuracyMeters: value));
  void refreshTimestamp() =>
      _update(_draft.copyWith(reportedAt: _clock().toUtc()));
  void updateVisibilityPreference(String value) =>
      _update(_draft.copyWith(visibilityPreference: value));
  void updateUrgency(String value) => _update(_draft.copyWith(urgency: value));
  void updatePeopleAffected(int value) =>
      _update(_draft.copyWith(peopleAffected: value));
  void updateInjured(bool value) =>
      _update(_draft.copyWith(hasInjuredOrTrapped: value));
  void updateAccessibilityNeeds(bool value) =>
      _update(_draft.copyWith(hasAccessibilityNeeds: value));
  void updateHazard(bool value) =>
      _update(_draft.copyWith(hasImmediateHazard: value));

  void next() {
    if (_step < totalSteps - 1) {
      _step++;
      notifyListeners();
    }
  }

  void back() {
    if (_step > 0) {
      _step--;
      notifyListeners();
    }
  }

  /// Stores the current draft now. Throws when it could not be stored.
  Future<void> persistDraft() {
    _autosaveStore.saveDraft(_draft);
    return _autosaveStore.flush();
  }

  /// Saves the report on this phone and returns whether that succeeded.
  Future<bool> submit() async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    notifyListeners();
    try {
      _autosaveStore.saveDraft(_draft);
      await _autosaveStore.completeDraft();
      _saveFailed = false;
      return true;
    } on Object {
      _saveFailed = true;
      return false;
    } finally {
      _isSubmitting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _update(IncidentReportDraft draft, {int? nextStep}) {
    _draft = draft;
    if (nextStep != null) _step = nextStep;
    _autosaveStore.saveDraft(_draft);
    unawaited(_trackAutosave());
    notifyListeners();
  }

  Future<void> _trackAutosave() async {
    var failed = false;
    try {
      await _autosaveStore.flush();
    } on Object {
      failed = true;
    }
    if (_isDisposed || failed == _saveFailed) return;
    _saveFailed = failed;
    notifyListeners();
  }
}

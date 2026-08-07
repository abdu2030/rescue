import 'package:flutter/foundation.dart';

import '../../domain/entities/incident_report_draft.dart';

abstract interface class IncidentDraftAutosaveStore {
  IncidentReportDraft? restoreDraft();

  void saveDraft(IncidentReportDraft draft);

  void clearDraft();
}

class MemoryIncidentDraftAutosaveStore implements IncidentDraftAutosaveStore {
  IncidentReportDraft? _draft;

  @override
  IncidentReportDraft? restoreDraft() => _draft;

  @override
  void saveDraft(IncidentReportDraft draft) {
    _draft = draft;
  }

  @override
  void clearDraft() {
    _draft = null;
  }
}

class IncidentReportController extends ChangeNotifier {
  IncidentReportController({
    IncidentDraftAutosaveStore? autosaveStore,
    DateTime Function()? clock,
  }) : _autosaveStore = autosaveStore ?? _sharedAutosaveStore,
       _clock = clock ?? DateTime.now {
    _draft =
        _autosaveStore.restoreDraft() ??
        IncidentReportDraft(reportedAt: _clock().toUtc());
  }

  static final MemoryIncidentDraftAutosaveStore _sharedAutosaveStore =
      MemoryIncidentDraftAutosaveStore();

  final IncidentDraftAutosaveStore _autosaveStore;
  final DateTime Function() _clock;
  int _step = 0;
  late IncidentReportDraft _draft;

  int get step => _step;
  int get totalSteps => 5;
  IncidentReportDraft get draft => _draft;
  bool get isReviewStep => _step == totalSteps - 1;
  bool get hasAutosavedDraft => _autosaveStore.restoreDraft() != null;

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
  void updateVoiceNote(bool value) =>
      _update(_draft.copyWith(hasVoiceNote: value));
  void updatePhoto(bool value) => _update(_draft.copyWith(hasPhoto: value));
  void updateVideo(bool value) => _update(_draft.copyWith(hasVideo: value));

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

  void clearAutosavedDraft() {
    _autosaveStore.clearDraft();
  }

  void _update(IncidentReportDraft draft, {int? nextStep}) {
    _draft = draft;
    if (nextStep != null) _step = nextStep;
    _autosaveStore.saveDraft(_draft);
    notifyListeners();
  }
}

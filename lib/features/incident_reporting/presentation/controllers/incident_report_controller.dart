import 'package:flutter/foundation.dart';

import '../../domain/entities/incident_report_draft.dart';

class IncidentReportController extends ChangeNotifier {
  int _step = 0;
  IncidentReportDraft _draft = const IncidentReportDraft();

  int get step => _step;
  int get totalSteps => 5;
  IncidentReportDraft get draft => _draft;
  bool get isReviewStep => _step == totalSteps - 1;

  void selectType(String type) {
    _draft = _draft.copyWith(type: type);
    _step = 1;
    notifyListeners();
  }

  void updateLocationMode(String value) =>
      _update(_draft.copyWith(locationMode: value));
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

  void _update(IncidentReportDraft draft) {
    _draft = draft;
    notifyListeners();
  }
}

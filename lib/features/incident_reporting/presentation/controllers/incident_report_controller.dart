import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/protocol/incident_payload.dart';
import '../../../position/domain/position_choice.dart';
import '../../../position/domain/position_finder.dart';
import '../../domain/entities/incident_report_draft.dart';
import '../../domain/entities/saved_incident.dart';
import '../../domain/incident_reporting_services.dart';

/// The way to a report. Everything else is added from the last step, and none of
/// it is needed.
enum ReportStep { kind, place, review }

class IncidentReportController extends ChangeNotifier {
  /// Continues the unfinished report with this [draftId]. Without one, a new
  /// report begins beside the unfinished ones, with the [type] that was chosen
  /// before.
  IncidentReportController({
    required IncidentDraftAutosaveStore autosaveStore,
    required PositionFinder positions,
    String? draftId,
    IncidentType? type,
    DateTime Function()? clock,
  }) : _autosaveStore = autosaveStore,
       _clock = clock ?? DateTime.now {
    final unfinished = _autosaveStore.unfinished
        .where((draft) => draft.draftId == draftId)
        .firstOrNull;
    isRestored = _isKept = unfinished != null;
    _draft = unfinished ?? IncidentReportDraft(reportedAt: _clock().toUtc());
    if (_draft.type != null) {
      _step = ReportStep.review;
    } else if (type != null) {
      selectType(type);
    }
    _firstStep = _step;
    search = positions.search(start: _draft.place, onChanged: _takePosition);
  }

  /// True when the person began this report earlier.
  late final bool isRestored;

  /// Goes on while the person answers other questions.
  late final PositionSearch search;

  final IncidentDraftAutosaveStore _autosaveStore;
  final DateTime Function() _clock;
  late final ReportStep _firstStep;
  ReportStep _step = ReportStep.kind;
  bool _saveFailed = false;
  bool _isSubmitting = false;
  bool _isDisposed = false;

  /// False until there is more than a kind. A sign pressed by mistake must not
  /// leave an unfinished report behind.
  late bool _isKept;
  late IncidentReportDraft _draft;

  ReportStep get step => _step;

  /// False on the step that opened first. Going back leaves the report there.
  bool get canGoBack => _step.index > _firstStep.index;
  IncidentReportDraft get draft => _draft;
  bool get isSubmitting => _isSubmitting;

  /// True when the latest details are not stored on this phone.
  bool get isUnsaved => _saveFailed || !_autosaveStore.isDurable;

  void selectType(IncidentType type) {
    _draft = _draft.copyWith(type: type);
    if (_step == ReportStep.kind) _step = ReportStep.place;
    if (_isKept) _keep();
    notifyListeners();
  }

  void updateDescription(String value) =>
      _update(_draft.copyWith(description: value));
  void describePlace(String words) =>
      _update(_draft.copyWith(place: _draft.place.withWords(words)));
  void refreshTimestamp() =>
      _update(_draft.copyWith(reportedAt: _clock().toUtc()));
  void updateVisibilityPreference(IncidentVisibility value) =>
      _update(_draft.copyWith(visibilityPreference: value));

  // Null takes an answer back.
  void updateUrgency(IncidentUrgency? value) =>
      _update(_draft.copyWith(urgency: () => value));
  void updatePeopleAffected(int? value, {bool orMore = false}) => _update(
    _draft.copyWith(peopleAffected: () => value, isPeopleMinimum: orMore),
  );
  void updateInjured(bool? value) =>
      _update(_draft.copyWith(hasInjuredOrTrapped: () => value));
  void updateAccessibilityNeeds(bool? value) =>
      _update(_draft.copyWith(hasAccessibilityNeeds: () => value));
  void updateHazard(bool? value) =>
      _update(_draft.copyWith(hasImmediateHazard: () => value));

  /// The person said where it is, or does not know it.
  void finishPlace() {
    _step = ReportStep.review;
    if (!_isKept) _keep();
    notifyListeners();
  }

  /// The person wants to go on with it later, even if it is only a kind.
  void finishLater() {
    if (!_isKept && _draft.type != null) _keep();
  }

  void back() {
    if (!canGoBack) return;
    _step = ReportStep.values[_step.index - 1];
    notifyListeners();
  }

  /// Stores the current draft now. Throws when it could not be stored.
  Future<void> persistDraft() {
    _autosaveStore.saveDraft(_draft);
    return _autosaveStore.flush();
  }

  /// Saves the report on this phone. Returns null when that did not succeed.
  Future<SavedIncident?> submit() async {
    if (_isSubmitting) return null;
    // Nothing may change any more while it is signed.
    search.finish();
    _isSubmitting = true;
    notifyListeners();
    try {
      _autosaveStore.saveDraft(_draft);
      final incident = await _autosaveStore.completeDraft(_draft.draftId);
      _saveFailed = false;
      return incident;
    } on Object {
      _saveFailed = true;
      return null;
    } finally {
      _isSubmitting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    search.dispose();
    super.dispose();
  }

  void _takePosition() {
    final place = _draft.place.withPosition(
      search.position,
      isWithheld: search.choice == PositionChoice.none,
    );
    place == _draft.place
        ? notifyListeners()
        : _update(_draft.copyWith(place: place));
  }

  void _update(IncidentReportDraft draft) {
    _draft = draft;
    _keep();
    notifyListeners();
  }

  void _keep() {
    _isKept = true;
    _autosaveStore.saveDraft(_draft);
    unawaited(_trackAutosave());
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

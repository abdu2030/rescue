import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/position/position.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../position/domain/position_choice.dart';
import '../../../position/domain/position_finder.dart';
import '../../domain/entities/saved_incident.dart';
import '../../domain/entities/sos_answer.dart';
import '../../domain/incident_reporting_services.dart';

enum SosStage {
  saving,
  notSaved,

  /// Saved. It stays on this phone until the countdown ends.
  waiting,

  /// Saved, and it may be passed on when that is possible.
  ready,
  cancelled,

  /// The person said that they are safe.
  ended,
}

class SosController extends ChangeNotifier {
  SosController({
    required Future<IncidentReportingServices> Function() openServices,
    required String languageCode,
    required PositionFinder positions,
    required Future<PositionChoice> Function() readPositionChoice,
  }) : _openServices = openServices,
       _languageCode = languageCode,
       _positions = positions,
       _readPositionChoice = readPositionChoice;

  /// Longer than for a report. Nobody may find the person without it.
  static const _patience = Duration(minutes: 2);

  final Future<IncidentReportingServices> Function() _openServices;
  final String _languageCode;
  final PositionFinder _positions;
  final Future<PositionChoice> Function() _readPositionChoice;

  SosOutbox? _outbox;
  SavedIncident? _incident;
  SosStage _stage = SosStage.saving;
  Timer? _countdown;
  int _secondsLeft = 0;
  bool _isChanging = false;
  bool _changeFailed = false;
  SosCancellation? _cancellation;
  int _questionIndex = 0;
  final _answers = <Type, SosAnswer>{};
  final _notStored = <SosAnswer>[];
  Future<void>? _storing;
  PositionSearch? _search;
  bool _answerFailed = false;
  bool _isDisposed = false;

  SosStage get stage => _stage;

  /// Set as soon as the SOS is stored.
  SavedIncident? get incident => _incident;
  int get secondsLeft => _secondsLeft;
  bool get isChanging => _isChanging;

  /// True when the last try to cancel or end the SOS was not stored.
  bool get changeFailed => _changeFailed;

  /// How the SOS was cancelled. Null until then.
  SosCancellation? get cancellation => _cancellation;

  /// Null when all of them were asked.
  SosQuestion? get question => _questionIndex < SosQuestion.values.length
      ? SosQuestion.values[_questionIndex]
      : null;

  /// The last answer to each question.
  Iterable<SosAnswer> get answers => _answers.values;

  /// True while an answer is not stored on this phone.
  bool get answerFailed => _answerFailed;

  /// What the SOS says about the place, once [isPlaceStored].
  ReportedPlace get place => switch (_answers[WhereYouAre]) {
    WhereYouAre(:final place) => place,
    _ => _incident?.place ?? const ReportedPlace(),
  };

  bool get isPlaceStored => !_notStored.any((it) => it is WhereYouAre);

  /// Null until the SOS is saved.
  PositionSearch? get search => _search;

  /// Stores a new SOS. Called at once, and again when the person retries.
  Future<void> save() async {
    _changeFailed = false;
    _cancellation = null;
    _questionIndex = 0;
    _answers.clear();
    _notStored.clear();
    _answerFailed = false;
    _search?.dispose();
    _search = null;
    _set(SosStage.saving);
    try {
      final outbox = (await _openServices()).sos;
      if (outbox == null) throw StateError('Encrypted storage is unavailable.');
      final incident = await outbox.save(
        languageCode: _languageCode,
        findPlace: _knownPlace,
      );
      _outbox = outbox;
      _incident = incident;
      _startCountdown(incident.waitsFor);
    } on Object {
      return _set(SosStage.notSaved);
    }
    await _findPosition();
  }

  Future<ReportedPlace> _knownPlace() async =>
      switch (await _readPositionChoice()) {
        PositionChoice.none => const ReportedPlace(isWithheld: true),
        final choice => ReportedPlace(
          position: await _positions.lastKnown(
            isRough: choice == PositionChoice.roughly,
          ),
        ),
      };

  /// Android's own question would cover the SOS. So it waits for a button.
  Future<void> _findPosition() async {
    final choice = await _readPositionChoice();
    if (_isDisposed || !_isOpen || _search != null) return;
    final search = _search = _positions.search(
      start: place,
      patience: _patience,
      onChanged: () {
        _tellPosition();
        _set(_stage);
      },
    );
    choice == PositionChoice.none
        ? search.withhold()
        : await search.measure(choice, asks: false);
  }

  bool get _isOpen => _stage == SosStage.waiting || _stage == SosStage.ready;

  void _tellPosition({bool isLast = false}) {
    final found = _search?.position;
    if (found == null || _isChanging || !_isOpen) return;
    if (_isNews(found, isLast: isLast || !_search!.isRunning)) {
      _keep(WhereYouAre(place.withPosition(found)));
    }
  }

  /// Each one is a signed message of its own. So small steps do not count.
  bool _isNews(Position found, {required bool isLast}) {
    final told = place.position;
    if (told == null ||
        !told.isMeasured ||
        !found.isMeasured ||
        told.isRounded != found.isRounded) {
      return found != told;
    }
    return found.capturedAt.difference(told.capturedAt) >
            PositionFinder.recent ||
        found.accuracyMeters * (isLast ? 2 : 4) <= told.accuracyMeters ||
        isLast && !found.meansSameAs(told);
  }

  /// Shows the next question at once. The answer is stored meanwhile.
  void answer(SosAnswer answer) {
    if (_isChanging) return;
    _keep(answer);
    skip();
  }

  void skip() {
    _questionIndex++;
    _set(_stage);
  }

  void askAgain() {
    _questionIndex = 0;
    _set(_stage);
  }

  void describePlace(String words) =>
      _keep(WhereYouAre(place.withWords(words)));

  Future<void> storeAgain() => _store();

  Future<void> cancel() => _change((outbox, incidentId) async {
    _cancellation = await outbox.cancel(incidentId);
    _finish(SosStage.cancelled);
  });

  Future<void> end() => _change((outbox, incidentId) async {
    await outbox.end(incidentId);
    _finish(SosStage.ended);
  });

  Future<void> passOnNow() => _change((outbox, incidentId) async {
    if (await outbox.passOnNow(incidentId)) _finish(SosStage.ready);
  }, mayFail: true);

  @override
  void dispose() {
    // The best until now. Nothing measures for an SOS without its page.
    _tellPosition(isLast: true);
    _search?.dispose();
    _isDisposed = true;
    _countdown?.cancel();
    super.dispose();
  }

  void _keep(SosAnswer answer) {
    if (_isChanging) return;
    _answers[answer.runtimeType] = answer;
    _notStored.add(answer);
    unawaited(_store());
  }

  Future<void> _store() => _storing ??= _storeAnswers();

  /// One after the other, because each one is a revision of the one before.
  Future<void> _storeAnswers() async {
    // Later than the caller, who sets [_storing].
    await null;
    var hasFailed = false;
    while (_notStored.isNotEmpty && !hasFailed) {
      try {
        await _outbox!.add(_incident!.incidentId, _notStored.first);
        _notStored.removeAt(0);
      } on Object {
        hasFailed = true;
      }
    }
    // In the same step as the last check, so that no answer is missed.
    _storing = null;
    _answerFailed = hasFailed;
    _set(_stage);
  }

  /// [mayFail] when nothing is lost, because it happens by itself later.
  Future<void> _change(
    Future<void> Function(SosOutbox outbox, String incidentId) action, {
    bool mayFail = false,
  }) async {
    final outbox = _outbox;
    final incident = _incident;
    if (outbox == null || incident == null || _isChanging) return;
    _isChanging = true;
    _changeFailed = false;
    _set(_stage);
    // Nothing can follow the end of an SOS.
    await _storing;
    try {
      await action(outbox, incident.incidentId);
    } on Object {
      _changeFailed = !mayFail;
    }
    _isChanging = false;
    _tellPosition();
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
    if (!_isOpen) _search?.dispose();
  }

  void _set(SosStage stage) {
    _stage = stage;
    if (!_isDisposed) notifyListeners();
  }
}

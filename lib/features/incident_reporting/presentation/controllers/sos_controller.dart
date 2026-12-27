import 'dart:async';

import 'package:flutter/foundation.dart';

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
  bool _changeFailed = false;
  SosCancellation? _cancellation;
  int _questionIndex = 0;
  final _answers = <Type, SosAnswer>{};
  final _notStored = <SosAnswer>[];
  Future<void>? _storing;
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

  /// Stores a new SOS. Called at once, and again when the person retries.
  Future<void> save() async {
    _changeFailed = false;
    _cancellation = null;
    _questionIndex = 0;
    _answers.clear();
    _notStored.clear();
    _answerFailed = false;
    _set(SosStage.saving);
    try {
      final outbox = (await _openServices()).sos;
      if (outbox == null) throw StateError('Encrypted storage is unavailable.');
      final incident = await outbox.save(languageCode: _languageCode);
      _outbox = outbox;
      _incident = incident;
      _startCountdown(incident.waitsFor);
    } on Object {
      _set(SosStage.notSaved);
    }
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

  void tellPlace(String place) => _keep(WhereYouAre(place));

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

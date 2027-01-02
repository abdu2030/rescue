import 'dart:async';

import 'package:rescue_device/device_reading.dart';

import '../../../core/position/map_point.dart';
import '../../../core/position/position.dart';
import '../../../core/protocol/incident_payload.dart';
import 'position_choice.dart';

/// Finds out where this phone is, in the moment in which somebody needs it.
///
/// It never follows the phone: every search ends by itself, and it rests while
/// the app is not on the screen (MAP-006).
class PositionFinder {
  PositionFinder(this._reader, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  /// Whoever comes this near sees the person.
  static const exactEnough = 20;

  /// Anything older does not say where the phone is now.
  static const recent = Duration(minutes: 10);

  /// An SOS says with its time also where the phone was before. Somebody below a
  /// fallen house may be out of reach of the satellites.
  static const oldest = Duration(hours: 24);

  /// Measured in this moment, and not before the search.
  static const _fresh = Duration(seconds: 15);

  /// How far somebody can walk in a second.
  static const _walking = 1.5;

  final PositionReader _reader;
  final DateTime Function() _clock;

  /// Those that measure, or that could after a change in the phone settings.
  final _open = <PositionSearch>{};
  bool _isVisible = true;

  DateTime get now => _clock();

  /// What the phone knows without measuring. So it can go into an SOS at once.
  Future<Position?> lastKnown({
    required bool isRough,
    Duration within = oldest,
  }) async {
    Position? best;
    for (final measured in await _reader.lastPositions()) {
      if (measured.age <= within) best = _better(best, _positionOf(measured));
    }
    return isRough ? best?.rounded() : best;
  }

  /// A search for one place, which begins with what is known of it.
  PositionSearch search({
    required void Function() onChanged,
    ReportedPlace start = const ReportedPlace(),
    Duration patience = const Duration(minutes: 1),
  }) => PositionSearch._(
    this,
    start: start,
    patience: patience,
    onChanged: onChanged,
  );

  /// Nobody sees that the phone measures while the app is hidden.
  void showApp({required bool isVisible}) {
    _isVisible = isVisible;
    for (final search in [..._open]) {
      isVisible ? search._go() : search._rest();
    }
  }

  /// Null when Android says something that no message could hold.
  Position? _positionOf(MeasuredPosition it) {
    final accuracy = it.accuracyMeters.ceil();
    if (accuracy > Position.leastExact) return null;
    return Position(
      MapPoint(it.latitude, it.longitude),
      accuracyMeters: accuracy < 1 ? 1 : accuracy,
      capturedAt: now.subtract(it.age),
      source: it.isSatellite ? PositionSource.gps : PositionSource.network,
    );
  }

  /// The one from which the person can be less far away now.
  Position? _better(Position? a, Position? b) =>
      a == null || b != null && _reach(b) < _reach(a) ? b : a;

  double _reach(Position it) =>
      it.accuracyMeters + _walking * now.difference(it.capturedAt).inSeconds;
}

/// What somebody chose for one place, and the search that follows from it.
class PositionSearch {
  PositionSearch._(
    this._finder, {
    required ReportedPlace start,
    required Duration patience,
    required void Function() onChanged,
  }) : _patience = patience,
       _onChanged = onChanged {
    final position = start.position;
    if (position != null) {
      _hold(position);
    } else if (start.isWithheld) {
      _choice = PositionChoice.none;
    }
  }

  final PositionFinder _finder;
  final Duration _patience;
  final void Function() _onChanged;

  /// As the phone measured it. It stays here when the person wants to give it only
  /// roughly.
  Position? _measured;
  Position? _pin;
  PositionChoice? _choice;
  PositionProblem? _problem;
  bool _isOnlyRough = false;
  bool _isAsking = false;
  bool _isMeasuring = false;
  StreamSubscription<MeasuredPosition>? _measuring;
  Timer? _clock;
  int _secondsLeft = 0;

  /// Counts the searches, so that a late answer does not reach the next one.
  int _round = 0;
  bool _isDisposed = false;

  DateTime get now => _finder.now;

  /// Null until the person chose something. Nothing is chosen for them.
  PositionChoice? get choice => _choice;

  Position? get position => switch (_choice) {
    PositionChoice.exact => _measured,
    PositionChoice.roughly => _measured?.rounded(),
    PositionChoice.pin => _pin,
    PositionChoice.none || null => null,
  };

  bool get isRunning => _isAsking || _isMeasuring;
  PositionProblem? get problem => _problem;

  /// Android gives this app only a rough position, whatever the person chose.
  bool get isOnlyRough => _isOnlyRough;

  /// Measures for [PositionChoice.exact] or [PositionChoice.roughly]. Android
  /// asks the person only when [asks].
  Future<void> measure(PositionChoice choice, {bool asks = true}) async {
    _choice = choice;
    if (choice == PositionChoice.exact && (_measured?.isRounded ?? false)) {
      _measured = null;
    }
    _stop();
    _problem = null;
    _isAsking = true;
    final round = _round;
    _changed();

    var access = await _finder._reader.positionAccess();
    if (access == PositionAccess.needsPermission && asks) {
      access = await _finder._reader.askForPosition();
    }
    if (round != _round) return;
    _isAsking = false;
    _isOnlyRough = access == PositionAccess.onlyRoughly;
    _problem = switch (access) {
      PositionAccess.ready || PositionAccess.onlyRoughly => null,
      PositionAccess.needsPermission => PositionProblem.needsPermission,
      PositionAccess.blocked => PositionProblem.blocked,
      PositionAccess.off => PositionProblem.off,
      PositionAccess.missing => PositionProblem.missing,
    };
    _finder._open.add(this);
    if (_problem != null) return _changed();

    _secondsLeft = _patience.inSeconds;
    _isMeasuring = true;
    for (final measured in await _finder._reader.lastPositions()) {
      if (round != _round) return;
      if (measured.age <= PositionFinder.recent) _take(measured);
    }
    if (round != _round) return;
    if (_finder._isVisible) _go();
    _changed();
  }

  /// The person may come from the settings of the phone.
  Future<void> _lookAgain() async {
    final round = _round;
    final access = await _finder._reader.positionAccess();
    final works =
        access == PositionAccess.ready || access == PositionAccess.onlyRoughly;
    if (works && round == _round) await measure(_choice!, asks: false);
  }

  /// As [measure], but it takes what was measured a moment ago. So the person can
  /// change only how exact it is.
  Future<void> choose(PositionChoice choice) async {
    final measured = _measured;
    final canUse =
        measured != null &&
        (choice == PositionChoice.roughly || !measured.isRounded) &&
        now.difference(measured.capturedAt) <= PositionFinder.recent;
    if (!canUse) return measure(choice);
    _choice = choice;
    _problem = null;
    _changed();
  }

  /// The person chose [position] on a map, or measured it there.
  void put(Position position) {
    _stop();
    _problem = null;
    _hold(position);
    _changed();
  }

  /// The person gives no position.
  void withhold() {
    _stop();
    _problem = null;
    _choice = PositionChoice.none;
    _changed();
  }

  /// Ends the search with what it has until now.
  void finish() {
    if (!isRunning) return;
    _stop();
    _problem = position == null ? PositionProblem.notFound : null;
    _changed();
  }

  void dispose() {
    _isDisposed = true;
    _stop();
  }

  void _hold(Position position) {
    if (position.isMeasured) {
      _measured = position;
      _choice = position.isRounded
          ? PositionChoice.roughly
          : PositionChoice.exact;
    } else {
      _pin = position;
      _choice = PositionChoice.pin;
    }
  }

  void _go() {
    if (!_isMeasuring) {
      unawaited(_lookAgain());
      return;
    }
    _clock ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (--_secondsLeft <= 0) finish();
    });
    _measuring ??= _finder._reader.positions.listen(
      _take,
      onError: (_) => finish(),
      onDone: finish,
    );
  }

  void _rest() {
    _clock?.cancel();
    _clock = null;
    unawaited(_measuring?.cancel());
    _measuring = null;
  }

  void _take(MeasuredPosition measured) {
    final found = _finder._positionOf(measured);
    if (found == null) return;
    final isBetter = _finder._better(_measured, found) == found;
    if (isBetter) _measured = found;
    if (found.accuracyMeters <= PositionFinder.exactEnough &&
        measured.age <= PositionFinder._fresh) {
      finish();
    } else if (isBetter) {
      _changed();
    }
  }

  void _stop() {
    _round++;
    _rest();
    _finder._open.remove(this);
    _isAsking = false;
    _isMeasuring = false;
  }

  void _changed() {
    if (!_isDisposed) _onChanged();
  }
}

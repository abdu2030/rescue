import '../../../core/position/position.dart';
import 'incident_change.dart';

/// An answer that counts, with everybody who gives it.
class CountingAnswer {
  const CountingAnswer(this.value, this.by);

  final Object value;

  /// The earliest first.
  final List<SaidChange> by;
}

/// What is known about one emergency. It is calculated from all changes, and no
/// clock and no order decides anything. So every phone that has the same changes
/// shows the same. The rules are in `docs/protocol/incident-changes-v1.md`.
class IncidentPicture {
  IncidentPicture._(this.changes, this._answers);

  factory IncidentPicture.of(Iterable<SaidChange> changes) {
    final ordered = changes.toList()
      ..sort((a, b) {
        final byTime = a.writtenAt.compareTo(b.writtenAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    return IncidentPicture._(List.unmodifiable(ordered), {
      for (final question in IncidentQuestion.values)
        question: _counting(question, ordered),
    });
  }

  /// All of them, the earliest first. None is ever left out.
  final List<SaidChange> changes;
  final Map<IncidentQuestion, List<CountingAnswer>> _answers;

  /// Empty while nobody answered it. More than one when they say different
  /// things.
  List<CountingAnswer> answersTo(IncidentQuestion question) =>
      _answers[question]!;

  /// Null while nobody answered it, and while it is open.
  Object? known(IncidentQuestion question) => switch (answersTo(question)) {
    [final answer] => answer.value,
    _ => null,
  };

  /// Members say different things, and somebody has to decide.
  bool isOpen(IncidentQuestion question) => answersTo(question).length > 1;

  Iterable<IncidentQuestion> get openQuestions =>
      IncidentQuestion.values.where(isOpen);

  /// What somebody names who answers [question] now, the own ones first.
  List<String> seenBy(String accountId, IncidentQuestion question) {
    final counting = answersTo(question).expand((answer) => answer.by);
    bool isOwn(SaidChange said) => said.content.accountId == accountId;
    return [
      ...counting.where(isOwn),
      ...counting.where((said) => !isOwn(said)),
    ].take(IncidentAnswer.mostSeen).map((said) => said.id).toList();
  }

  static List<CountingAnswer> _counting(
    IncidentQuestion question,
    List<SaidChange> ordered,
  ) {
    final there = {
      for (final said in ordered)
        if (said.content.answers.containsKey(question)) said.id: said,
    };
    IncidentAnswer answerOf(SaidChange said) => said.content.answers[question]!;

    // By which others each one was replaced, and the other way round.
    final replacedBy = {for (final id in there.keys) id: <String>[]};
    final replaces = {for (final id in there.keys) id: <String>[]};
    for (final said in there.values) {
      final seen = [for (final id in answerOf(said).seen) ?there[id]];
      final sayTheSame = _groups(question, seen, answerOf).length == 1;
      for (final other in seen) {
        if (sayTheSame ||
            said.content.isDecision ||
            said.content.accountId == other.content.accountId) {
          replacedBy[other.id]!.add(said.id);
          replaces[said.id]!.add(other.id);
        }
      }
    }

    // In a circle, each one comes after the other. Then none of them is gone,
    // unless one outside of the circle replaced one of them.
    final circle = _circles(replacedBy, replaces);
    final gone = {
      for (final MapEntry(key: id, value: later) in replacedBy.entries)
        if (later.any((next) => circle[next] != circle[id])) circle[id],
    };

    final counting = there.values.where(
      (said) => !gone.contains(circle[said.id]),
    );
    return [
      for (final by in _groups(question, counting, answerOf))
        CountingAnswer(
          _valueOf(question, by.map((said) => answerOf(said).value)),
          List.unmodifiable(by),
        ),
    ];
  }

  /// Those who agree with each other, or with somebody who agrees with the next
  /// one. So it does not matter who is looked at first.
  static List<List<SaidChange>> _groups(
    IncidentQuestion question,
    Iterable<SaidChange> said,
    IncidentAnswer Function(SaidChange said) answerOf,
  ) {
    var groups = <List<SaidChange>>[];
    for (final next in said) {
      bool isWithNext(List<SaidChange> group) =>
          // All others of a group say exactly the same.
          (question == IncidentQuestion.position ? group : group.take(1)).any(
            (it) => question.isSame(answerOf(it).value, answerOf(next).value),
          );
      final same = groups.where(isWithNext).toList();
      if (same.isEmpty) {
        groups.add([next]);
        continue;
      }
      same.first.add(next);
      // The next one may connect two groups.
      for (final other in same.skip(1)) {
        same.first.addAll(other);
      }
      groups = [
        for (final group in groups)
          if (group == same.first || !same.contains(group)) group,
      ];
    }
    return groups;
  }

  /// What a group says. Of several positions it is the most exact one, and of
  /// those the latest. What follows only makes every phone take the same.
  static Object _valueOf(IncidentQuestion question, Iterable<Object> values) {
    if (question != IncidentQuestion.position) return values.first;
    List<int> order(Object value) {
      final pin = Position.read(value)!;
      return [
        pin.accuracyMeters,
        -pin.capturedAt.millisecondsSinceEpoch,
        pin.point.latitudeE7,
        pin.point.longitudeE7,
        pin.source.index,
      ];
    }

    return values.reduce((a, b) {
      final (first, second) = (order(a), order(b));
      for (var i = 0; i < first.length; i++) {
        if (first[i] != second[i]) return first[i] < second[i] ? a : b;
      }
      return a;
    });
  }

  /// The number of the circle of each one. Whoever is in none has one alone.
  ///
  /// This is the way of Kosaraju. It looks at everything only twice, so nobody
  /// can stop a phone with many answers that name each other.
  static Map<String, int> _circles(
    Map<String, List<String>> after,
    Map<String, List<String>> before,
  ) {
    final found = <String>{};
    final finished = <String>[];
    for (final start in after.keys) {
      if (!found.add(start)) continue;
      final way = [(id: start, next: after[start]!.iterator)];
      while (way.isNotEmpty) {
        final (:id, :next) = way.last;
        if (!next.moveNext()) {
          finished.add(id);
          way.removeLast();
        } else if (found.add(next.current)) {
          way.add((id: next.current, next: after[next.current]!.iterator));
        }
      }
    }
    final circles = <String, int>{};
    for (final (number, start) in finished.reversed.indexed) {
      final open = [start];
      while (open.isNotEmpty) {
        final id = open.removeLast();
        if (circles.containsKey(id)) continue;
        circles[id] = number;
        open.addAll(before[id]!);
      }
    }
    return circles;
  }
}

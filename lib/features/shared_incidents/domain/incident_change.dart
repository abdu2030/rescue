import '../../../core/position/position.dart';
import '../../../core/protocol/incident_payload.dart';
import '../../../core/protocol/plain_text.dart';

/// What members can answer about an emergency. The names are those of
/// `docs/protocol/incident-changes-v1.md`.
enum IncidentQuestion {
  incidentType,
  urgency,
  peopleAffected,
  hasInjuredOrTrapped,
  hasAccessibilityNeeds,
  hasImmediateHazard,
  place,

  /// A pin on a map, or where the phone of a member was.
  position;

  static const mostPeople = 999;
  static const longestPlace = 200;

  /// Whether [value] can be an answer. It is what the message holds: the name of
  /// a kind, a number, yes or no, words, or a [Position] as JSON.
  bool accepts(Object? value) => switch (this) {
    incidentType => IncidentType.values.any((type) => type.name == value),
    urgency => IncidentUrgency.values.any((urgency) => urgency.name == value),
    peopleAffected => value is int && value >= 0 && value <= mostPeople,
    hasInjuredOrTrapped ||
    hasAccessibilityNeeds ||
    hasImmediateHazard => value is bool,
    place => isPlainLine(value, most: longestPlace),
    position => Position.read(value) != null,
  };

  /// Whether two people who answer [a] and [b] agree.
  bool isSame(Object a, Object b) => switch (this) {
    position => Position.read(a)!.meansSameAs(Position.read(b)!),
    _ => a == b,
  };
}

class IncidentAnswer {
  const IncidentAnswer(this.value, {this.seen = const []});

  /// How many others an answer can name.
  static const mostSeen = 20;

  final Object value;

  /// The changes whose answer counted for the writer at that moment, by their
  /// message ids.
  final List<String> seen;
}

/// What a member says about an emergency. Nobody changes it later. Something
/// newer is a change of its own.
class IncidentChange {
  const IncidentChange({
    required this.accountId,
    required this.incidentId,
    this.answers = const {},
    this.note,
    this.isDecision = false,
  });

  static const longestNote = 1000;
  static final _incidentId = RegExp(r'^inc_[0-9a-f]{32}$');
  static final _messageId = RegExp(r'^msg_[0-9a-f]{32}$');

  /// Who wrote it.
  final String accountId;
  final String incidentId;
  final Map<IncidentQuestion, IncidentAnswer> answers;
  final String? note;

  /// A coordinator chose between answers that say different things.
  final bool isDecision;

  /// Null unless it is exactly as the protocol says.
  static IncidentChange? read(Object? payload) {
    if (payload case {
      'accountId': final String accountId,
      'incidentId': final String incidentId,
      'changes': final Map<String, Object?> changes,
    } when _incidentId.hasMatch(incidentId)) {
      final hasNote = payload.containsKey('note');
      final note = payload['note'];
      final isDecision = payload.containsKey('isDecision');
      final answers = {
        for (final MapEntry(key: name, :value) in changes.entries)
          ?IncidentQuestion.values.asNameMap()[name]: ?_answer(name, value),
      };
      if (payload.length == 3 + (hasNote ? 1 : 0) + (isDecision ? 1 : 0) &&
          answers.length == changes.length &&
          (hasNote
              ? isPlainText(note, most: longestNote)
              : answers.isNotEmpty) &&
          (!isDecision ||
              payload['isDecision'] == true && answers.isNotEmpty)) {
        return IncidentChange(
          accountId: accountId,
          incidentId: incidentId,
          answers: Map.unmodifiable(answers),
          note: note as String?,
          isDecision: isDecision,
        );
      }
    }
    return null;
  }

  static IncidentAnswer? _answer(String name, Object? json) => switch (json) {
    {'value': final Object value, 'seen': final List<Object?> seen}
        when json.length == 2 &&
            (IncidentQuestion.values.asNameMap()[name]?.accepts(value) ??
                false) &&
            seen.length <= IncidentAnswer.mostSeen &&
            seen.toSet().length == seen.length &&
            seen.every((id) => id is String && _messageId.hasMatch(id)) =>
      IncidentAnswer(value, seen: List.unmodifiable(seen.cast<String>())),
    _ => null,
  };

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'incidentId': incidentId,
    'changes': {
      for (final MapEntry(key: question, value: answer) in answers.entries)
        question.name: {'value': answer.value, 'seen': answer.seen},
    },
    'note': ?note,
    if (isDecision) 'isDecision': true,
  };
}

/// A change as this phone has it.
class SaidChange {
  const SaidChange(
    this.content, {
    required this.id,
    required this.organisationId,
    this.regionId,
    required this.writtenAt,
    required this.isConfirmed,
  });

  /// The number of its message.
  final String id;
  final String organisationId;

  /// The area of the emergency. Null when it is for the whole organisation, or
  /// when this phone does not know it yet.
  final String? regionId;
  final IncidentChange content;

  /// On the clock of the server when that is known, otherwise on the one of this
  /// phone. It only puts them in an order to read. It decides nothing.
  final DateTime writtenAt;

  /// False while only this phone is sure to have it.
  final bool isConfirmed;
}

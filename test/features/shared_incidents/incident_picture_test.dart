import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';

void main() {
  final fixture =
      jsonDecode(
            File(
              'docs/protocol/fixtures/incident-changes.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  final incidentId = 'inc_${'5' * 32}';

  group('the content of a change', () {
    final good = fixture['good']! as Map<String, Object?>;
    final bad = fixture['bad']! as Map<String, Object?>;

    for (final MapEntry(key: name, value: content) in good.entries) {
      test('can be: $name', () {
        final change = IncidentChange.read(content);
        expect(change, isNotNull);
        expect(change!.toJson(), content);
      });
    }
    for (final MapEntry(key: name, value: content) in bad.entries) {
      test('cannot be: $name', () {
        expect(IncidentChange.read(content), isNull);
      });
    }

    test('is no other kind of thing', () {
      for (final content in [null, 'text', <Object?>[], <String, Object?>{}]) {
        expect(IncidentChange.read(content), isNull);
      }
    });
  });

  SaidChange said(Object? json, {required int minute}) {
    final content = {...json! as Map<String, Object?>};
    final id = content.remove('messageId')! as String;
    return SaidChange(
      IncidentChange.read({'incidentId': incidentId, ...content})!,
      id: id,
      organisationId: 'org_fire',
      writtenAt: DateTime.utc(2026, 8, 5, 8, minute),
      isConfirmed: true,
    );
  }

  test('thousands of answers that name each other stop no phone', () {
    const count = 5000;
    String id(int number) => 'msg_${number.toRadixString(16).padLeft(32, '0')}';
    final answers = IncidentPicture.of([
      for (var i = 0; i < count; i++)
        said({
          'messageId': id(i),
          'accountId': 'acc_abeba',
          'changes': {
            'peopleAffected': {
              'value': i % 2,
              'seen': [
                for (var next = 1; next <= IncidentAnswer.mostSeen; next++)
                  id((i + next * 37) % count),
              ],
            },
          },
        }, minute: 0),
    ]).answersTo(IncidentQuestion.peopleAffected);
    expect([for (final answer in answers) answer.by.length], [2500, 2500]);
  });

  /// Every question with its answers, each with the numbers of its changes.
  Map<String, Map<String, Set<String>>> counting(IncidentPicture picture) => {
    for (final question in IncidentQuestion.values)
      if (picture.answersTo(question) case final answers
          when answers.isNotEmpty)
        question.name: {
          for (final answer in answers)
            // A pin is a map, and two maps are never the same key.
            jsonEncode(answer.value): {for (final said in answer.by) said.id},
        },
  };

  group('whatever the order and the clocks', () {
    for (final json in fixture['cases']! as List) {
      final example = json as Map<String, Object?>;
      final changes = example['changes']! as List<Object?>;
      final counts = example['counts']! as Map<String, Object?>;

      test(example['name']! as String, () {
        final expected = {
          for (final MapEntry(key: question, value: answers) in counts.entries)
            question: {
              for (final answer in answers! as List)
                jsonEncode((answer as Map)['value']): {...answer['by'] as List},
            },
        };
        for (final order in _orders(changes)) {
          // The first one is the oldest, so the clocks change as well.
          final picture = IncidentPicture.of([
            for (final (i, change) in order.indexed) said(change, minute: i),
          ]);
          expect(counting(picture), expected);
          expect(picture.changes, hasLength(changes.length));
          expect(
            picture.openQuestions.map((question) => question.name),
            unorderedEquals([
              for (final MapEntry(:key, :value) in expected.entries)
                if (value.length > 1) key,
            ]),
          );
        }
      });
    }
  });

  Map<String, Object?> people(
    int number,
    int value, {
    String by = 'acc_abeba',
  }) => {
    'messageId': 'msg_${'$number'.padLeft(32, '0')}',
    'accountId': by,
    'changes': {
      'peopleAffected': {'value': value, 'seen': <String>[]},
    },
  };

  test('everything is there in the order in which it was written', () {
    final picture = IncidentPicture.of([
      said(people(3, 3), minute: 1),
      said(people(2, 2), minute: 2),
      said(people(1, 1), minute: 1),
    ]);
    expect(
      [
        for (final change in picture.changes)
          change.content.answers.values.single.value,
      ],
      [1, 3, 2],
    );
  });

  test('a new answer names what counts, the own ones first', () {
    const question = IncidentQuestion.peopleAffected;
    final picture = IncidentPicture.of([
      for (var i = 0; i < 25; i++)
        said(people(i, i, by: i < 22 ? 'acc_dawit' : 'acc_abeba'), minute: i),
    ]);
    final seen = picture.seenBy('acc_abeba', question);

    expect(seen, hasLength(IncidentAnswer.mostSeen));
    expect(seen.take(3), [
      for (var i = 22; i < 25; i++) 'msg_${'$i'.padLeft(32, '0')}',
    ]);
    expect(picture.known(question), isNull);
    expect(picture.seenBy('acc_abeba', IncidentQuestion.place), isEmpty);
  });
}

Iterable<List<T>> _orders<T>(List<T> all) sync* {
  if (all.length < 2) {
    yield all;
    return;
  }
  for (final (i, first) in all.indexed) {
    for (final rest in _orders([...all.take(i), ...all.skip(i + 1)])) {
      yield [first, ...rest];
    }
  }
}

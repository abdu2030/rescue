import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_attachment.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';
import 'package:rescue/features/incident_reporting/presentation/evidence_text.dart';

import '../../../support/english_texts.dart';

void main() {
  test('every problem says that nothing was added or what to do', () {
    final texts = {
      for (final reason in EvidenceFailureReason.values)
        reason: evidenceFailureMessage(
          englishTexts,
          reason,
          const EvidencePolicy(),
        ),
    };
    expect(
      texts.values.toSet(),
      hasLength(EvidenceFailureReason.values.length),
    );
    for (final MapEntry(key: reason, value: text) in texts.entries) {
      expect(
        text,
        matches(
          RegExp(
            'not added|Nothing was added|cannot be added|Remove|continue without',
          ),
        ),
        reason: reason.name,
      );
    }
  });

  test('every kind of evidence has its own name', () {
    expect({
      for (final kind in EvidenceKind.values)
        englishTexts.evidenceKind(kind.name),
    }, hasLength(EvidenceKind.values.length));
  });

  test('shows the recording time in minutes and seconds', () {
    expect(formatRecordingTime(const Duration(seconds: 5)), '0:05');
    expect(
      formatRecordingTime(const Duration(minutes: 2, seconds: 30)),
      '2:30',
    );
  });
}

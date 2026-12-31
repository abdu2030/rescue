import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/domain/entities/tracked_incident.dart';
import 'package:rescue/features/delivery_tracking/presentation/delivery_texts.dart';
import 'package:rescue/l10n/report_travel.dart';

import '../../../support/english_texts.dart';

void main() {
  /// Words that say that somebody else has the report.
  final promises = RegExp(
    r'\b(sent|delivered|received|seen|confirmed)\b',
    caseSensitive: false,
  );

  test('no state claims more than its receipt proves', () {
    const proven = {
      ReceiptState.received,
      ReceiptState.acknowledged,
      ReceiptState.verified,
    };
    for (final state in ReceiptState.values) {
      expect(
        promises.hasMatch(stateText(englishTexts, state, phoneCount: 2)),
        proven.contains(state),
        reason: state.name,
      );
    }
  });

  test('every state has its own words and explains itself', () {
    final texts = {
      for (final state in ReceiptState.values) stateText(englishTexts, state),
    };
    expect(texts, hasLength(ReceiptState.values.length));
    for (final state in ReceiptState.values) {
      for (final travel in ReportTravel.values) {
        final note = stateNote(englishTexts, state, travel);
        expect(note, endsWith('.'), reason: state.name);
      }
      // Colour is never the only sign.
      expect(stateIcon(state), isNotNull);
    }
  });

  test('help is never promised', () {
    for (final travel in ReportTravel.values) {
      String note(ReceiptState state) => stateNote(englishTexts, state, travel);
      expect(note(ReceiptState.acknowledged), contains('not a promise'));
      expect(note(ReceiptState.verified), contains('not a promise'));
      expect(note(ReceiptState.relayed), contains('does not mean'));
      expect(
        note(ReceiptState.queued),
        allOf(contains('Only this phone has it'), contains('emergency number')),
      );
      expect(
        note(ReceiptState.queued).contains('cannot pass reports on'),
        !travel.works,
      );
      expect(
        note(ReceiptState.queued).contains('over the internet'),
        travel.usesInternet,
      );
    }
  });

  test('counts the phones that carry a report', () {
    expect(
      stateText(englishTexts, ReceiptState.relayed, phoneCount: 1),
      '1 phone nearby is carrying it',
    );
    expect(
      stateText(englishTexts, ReceiptState.relayed, phoneCount: 3),
      '3 phones nearby are carrying it',
    );
  });

  test('names every reason, failure and changed field', () {
    expect({
      for (final reason in RefusalReason.values)
        refusalText(englishTexts, reason),
    }, hasLength(RefusalReason.values.length));
    expect({
      for (final failure in PassOnFailure.values)
        failureText(englishTexts, failure),
    }, hasLength(PassOnFailure.values.length));
    expect({
      for (final field in IncidentField.values) fieldText(englishTexts, field),
    }, hasLength(IncidentField.values.length));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/delivery_receipt.dart';
import 'package:rescue/core/protocol/receipt_state.dart';
import 'package:rescue/features/delivery_tracking/domain/entities/tracked_incident.dart';
import 'package:rescue/features/delivery_tracking/presentation/delivery_texts.dart';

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
        promises.hasMatch(stateText(state, phoneCount: 2)),
        proven.contains(state),
        reason: state.name,
      );
    }
  });

  test('every state has its own words and explains itself', () {
    final texts = {for (final state in ReceiptState.values) stateText(state)};
    expect(texts, hasLength(ReceiptState.values.length));
    for (final state in ReceiptState.values) {
      expect(stateNote(state), endsWith('.'), reason: state.name);
      // Colour is never the only sign.
      expect(stateIcon(state), isNotNull);
    }
  });

  test('help is never promised', () {
    for (final state in [ReceiptState.acknowledged, ReceiptState.verified]) {
      expect(stateNote(state), contains('not a promise'));
    }
    expect(stateNote(ReceiptState.relayed), contains('does not mean'));
    expect(stateNote(ReceiptState.queued), contains('Only this phone has it'));
  });

  test('counts the phones that carry a report', () {
    expect(
      stateText(ReceiptState.relayed, phoneCount: 1),
      '1 phone nearby is carrying it',
    );
    expect(
      stateText(ReceiptState.relayed, phoneCount: 3),
      '3 phones nearby are carrying it',
    );
  });

  test('names every reason, failure and changed field', () {
    expect({
      for (final reason in RefusalReason.values) refusalText(reason),
    }, hasLength(RefusalReason.values.length));
    expect({
      for (final failure in PassOnFailure.values) failureText(failure),
    }, hasLength(PassOnFailure.values.length));
    expect({
      for (final field in IncidentField.values) fieldText(field),
    }, hasLength(IncidentField.values.length));
  });
}

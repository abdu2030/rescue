import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/device/supply_level.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';
import 'package:rescue/features/diagnostics/domain/diagnostic_report.dart';
import 'package:rescue_device/device_reading.dart';

import '../../../support/fake_phone_diagnostics.dart';

void main() {
  bool? answer(ReadinessTopic topic, PhoneStatus status) =>
      status.checks.singleWhere((check) => check.topic == topic).isReady;

  test('asks each question once', () {
    expect(
      phoneStatus().checks.map((check) => check.topic),
      ReadinessTopic.values,
    );
    expect(phoneStatus().checks.every((check) => check.isReady!), isTrue);
  });

  test('says that it does not know instead of guessing', () {
    final status = phoneStatus(device: const DeviceReading(), stored: null);
    expect(answer(ReadinessTopic.saving, status), isFalse);
    for (final topic in ReadinessTopic.values.skip(1)) {
      expect(answer(topic, status), isNull, reason: topic.name);
    }
    expect(status.isSpaceLow, isFalse);
  });

  test('warns below 500 MB', () {
    for (final (bytes, isLow) in [
      (lowSpaceBytes, false),
      (lowSpaceBytes - 1, true),
    ]) {
      final status = phoneStatus(device: DeviceReading(freeBytes: bytes));
      expect(status.isSpaceLow, isLow);
      expect(answer(ReadinessTopic.space, status), !isLow);
    }
  });

  test('a low battery is fine while it charges', () {
    for (final (percent, isCharging, isReady) in [
      (20, false, true),
      (19, false, false),
      (3, true, true),
    ]) {
      final status = phoneStatus(
        device: DeviceReading(batteryPercent: percent, isCharging: isCharging),
      );
      expect(answer(ReadinessTopic.battery, status), isReady);
    }
  });

  test('does not call it "no reports" when some may be lost', () {
    PhoneStatus status(Duration age) => phoneStatus(
      stored: StoredStatus(
        schemaVersion: 6,
        hasReserve: true,
        waitingReports: 0,
        unfinishedDrafts: 0,
        messages: const {},
        refusedReceipts: 0,
        evidenceFiles: 0,
        evidenceBytes: 0,
        damagedAt: phoneStatus().checkedAt.subtract(age),
      ),
    );
    final recent = status(const Duration(hours: 71));
    expect(answer(ReadinessTopic.waiting, recent), isNull);
    expect(answer(ReadinessTopic.saving, recent), isTrue);
    // A report that was lost before would have expired by now.
    final old = status(const Duration(hours: 72));
    expect(answer(ReadinessTopic.waiting, old), isTrue);
  });

  test('the report to share says how often and why, but not who', () {
    final status = phoneStatus(
      stored: const StoredStatus(
        schemaVersion: 8,
        hasReserve: true,
        waitingReports: 0,
        unfinishedDrafts: 0,
        messages: {},
        refusedReceipts: 0,
        refusedSessions: {'wrongProof': 2},
        carriedReports: 3,
        cancelledReports: 1,
        carriedFiles: 2,
        carriedBytes: 3 * 1024 * 1024,
        arrivedAgain: 2,
        refusedMessages: {'notValid': 4, 'tooOld': 1},
        evidenceFiles: 0,
        evidenceBytes: 0,
      ),
    );
    expect(
      diagnosticReport(status, nearbyStatus(), null),
      allOf([
        contains('Phones turned away, wrongProof: 2\n'),
        contains('Reports carried for others: 3\n'),
        contains('Cancelled reports of others: 1\n'),
        contains('Files carried for others: 2\n'),
        contains('Size of files carried for others: 3.0 MB\n'),
        contains('Messages that came more than once: 2\n'),
        contains('Messages not taken, notValid: 4\n'),
        contains('Messages not taken, tooOld: 1\n'),
      ]),
    );
  });

  test('a network without internet does not count', () {
    for (final internet in InternetAccess.values) {
      final status = phoneStatus(device: DeviceReading(internet: internet));
      expect(
        answer(ReadinessTopic.internet, status),
        internet == InternetAccess.working,
      );
    }
  });
}

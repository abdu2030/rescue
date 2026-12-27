import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/diagnostics/diagnostics.dart';

import '../../../support/fake_phone_diagnostics.dart';

void main() {
  test('measures again after each change in the storage', () async {
    final diagnostics = FakePhoneDiagnostics();
    final controller = PhoneStatusController(diagnostics);
    await controller.refresh();
    expect(diagnostics.reads, 1);

    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 2);

    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 3);

    controller.dispose();
    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 3);
  });

  test('changes during a measurement lead to exactly one more', () async {
    final diagnostics = _SlowDiagnostics();
    final controller = PhoneStatusController(diagnostics);
    addTearDown(controller.dispose);
    diagnostics.finish();
    await controller.refresh();
    expect(diagnostics.reads, 1);

    diagnostics.hold();
    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 2);
    diagnostics
      ..announce()
      ..announce();
    await pumpEventQueue();
    diagnostics.finish();
    await pumpEventQueue();
    expect(diagnostics.reads, 3);
  });

  test('waits for a storage that works', () async {
    final diagnostics = FakePhoneDiagnostics(phoneStatus(stored: null));
    final controller = PhoneStatusController(diagnostics);
    addTearDown(controller.dispose);
    await controller.refresh();
    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 1);

    diagnostics.status = phoneStatus();
    await controller.refresh();
    await controller.refresh();
    diagnostics.announce();
    await pumpEventQueue();
    expect(diagnostics.reads, 4, reason: 'it listens only once');
  });
}

/// Ends a measurement only when the test says so.
class _SlowDiagnostics extends FakePhoneDiagnostics {
  Completer<void> _end = Completer();

  void hold() => _end = Completer();
  void finish() => _end.complete();

  @override
  Future<PhoneStatus> read() async {
    final status = await super.read();
    await _end.future;
    return status;
  }
}

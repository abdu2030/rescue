import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/incident_reporting/domain/entities/evidence_policy.dart';
import 'package:rescue/features/incident_reporting/domain/incident_reporting_services.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/evidence_controller.dart';

import '../../../../support/evidence_fakes.dart';

void main() {
  late FakeEvidenceRepository repository;
  late FakeCaptureSource capture;
  late EvidenceController controller;
  late int persisted;

  EvidenceController create({
    EvidencePolicy policy = const EvidencePolicy(),
    String? interruptedDraftId,
  }) {
    return EvidenceController(
      services: EvidenceServices(
        repository: repository,
        capture: capture,
        policy: policy,
      ),
      draftId: 'drf_1',
      interruptedDraftId: interruptedDraftId,
      persistDraft: () async => persisted++,
    );
  }

  setUp(() {
    repository = FakeEvidenceRepository();
    capture = FakeCaptureSource();
    persisted = 0;
    controller = create();
  });

  test('stores the draft before its evidence', () async {
    await controller.takePhoto();

    expect(persisted, 1);
    expect(controller.attachments, hasLength(1));
    expect(controller.activity, EvidenceActivity.idle);
  });

  test('cancelling the camera changes nothing', () async {
    capture.photo = null;

    await controller.takePhoto();

    expect(controller.attachments, isEmpty);
    expect(controller.failure, isNull);
    expect(controller.canAdd, isTrue);
  });

  test('explains capture and storage failures, then allows a retry', () async {
    capture.failure = EvidenceFailureReason.permissionDenied;
    await controller.takePhoto();
    expect(controller.failure, EvidenceFailureReason.permissionDenied);

    capture.failure = null;
    repository.failure = EvidenceFailureReason.deviceStorageFull;
    await controller.takePhoto();
    expect(controller.failure, EvidenceFailureReason.deviceStorageFull);
    expect(controller.attachments, isEmpty);

    repository.failure = null;
    await controller.takePhoto();
    expect(controller.failure, isNull);
    expect(controller.attachments, hasLength(1));
  });

  test('a slow preview does not block or disturb the next capture', () async {
    final preview = repository.variantsReady = Completer<void>();
    unawaited(controller.takePhoto());
    await pumpEventQueue();
    expect(controller.attachments, hasLength(1));
    expect(controller.canAdd, isTrue);

    await controller.startVoiceNote();
    preview.complete();
    await pumpEventQueue();

    expect(controller.activity, EvidenceActivity.recording);
    await controller.discardVoiceNote();
  });

  test('stops adding when the report is full', () async {
    controller = create(policy: const EvidencePolicy(maxFilesPerReport: 1));

    await controller.takePhoto();
    await controller.takePhoto();

    expect(controller.isFull, isTrue);
    expect(controller.attachments, hasLength(1));
  });

  test('adds media recovered after the system closed the app', () async {
    capture.interrupted = const [capturedPhoto];
    controller = create(interruptedDraftId: 'drf_1');

    await controller.load();

    expect(controller.attachments, hasLength(1));
  });

  test('a recovered photo never gets into another report', () async {
    capture.interrupted = const [capturedPhoto];
    controller = create(interruptedDraftId: 'drf_2');
    await controller.load();
    expect(controller.attachments, isEmpty);
    expect(repository.stored.single.draftId, 'drf_2');

    // That it could not be stored says nothing about the open report.
    repository.failure = EvidenceFailureReason.deviceStorageFull;
    await controller.load();
    expect(controller.failure, isNull);

    // Its report was deleted.
    repository.failure = null;
    await create().load();
    expect(repository.stored, hasLength(1));
  });

  test('the report is the last changed one while the camera is open', () async {
    capture.photo = null;
    await controller.takePhoto();
    expect(persisted, 1);
  });

  test('discarding a recording stores nothing', () async {
    await controller.startVoiceNote();
    expect(capture.isRecording, isTrue);

    await controller.discardVoiceNote();

    expect(capture.isRecording, isFalse);
    expect(repository.stored, isEmpty);
    expect(controller.canAdd, isTrue);
  });

  test('closing the wizard keeps a running recording', () async {
    await controller.startVoiceNote();

    controller.dispose();
    await pumpEventQueue();

    expect(capture.isRecording, isFalse);
    expect(repository.stored, hasLength(1));
  });

  testWidgets('recording stops by itself at the time limit', (tester) async {
    controller = create(
      policy: const EvidencePolicy(maxVoiceNoteDuration: Duration(seconds: 3)),
    );
    await controller.startVoiceNote();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(controller.recorded, const Duration(seconds: 2));

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(capture.isRecording, isFalse);
    expect(controller.attachments, hasLength(1));
  });

  test('removes evidence', () async {
    await controller.takePhoto();

    await controller.remove('att_1');

    expect(repository.removed, ['att_1']);
    expect(controller.attachments, isEmpty);
  });
}

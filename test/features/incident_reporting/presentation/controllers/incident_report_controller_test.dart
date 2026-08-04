import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/features/incident_reporting/presentation/controllers/incident_report_controller.dart';

void main() {
  test('selecting an incident type advances to location step', () {
    final controller = IncidentReportController();

    controller.selectType('Flood');

    expect(controller.step, 1);
    expect(controller.draft.type, 'Flood');
  });

  test('queued draft state survives controller listener rebuilds', () {
    final controller = IncidentReportController();
    var changes = 0;
    controller.addListener(() => changes++);

    controller.updateLocationMode('Share approximate location');
    controller.updatePeopleAffected(5);
    controller.updateVoiceNote(false);
    controller.updatePhoto(true);

    expect(changes, 4);
    expect(controller.draft.locationMode, 'Share approximate location');
    expect(controller.draft.peopleAffected, 5);
    expect(controller.draft.attachmentLabels, ['Photo, 1.8 MB']);
  });
}

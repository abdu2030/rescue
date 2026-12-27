import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/incident_payload.dart';
import 'package:rescue/features/incident_reporting/domain/entities/incident_report_draft.dart';

void main() {
  IncidentReportDraft read(Object? type, Object? urgency, Object? visibility) =>
      IncidentReportDraft.fromJson({
        'type': type,
        'urgency': urgency,
        'visibilityPreference': visibility,
      });

  test('keeps every choice', () {
    for (final type in IncidentType.values) {
      for (final urgency in IncidentUrgency.values) {
        for (final visibility in IncidentVisibility.values) {
          final draft = IncidentReportDraft.fromJson(
            IncidentReportDraft(
              type: type,
              urgency: urgency,
              visibilityPreference: visibility,
            ).toJson(),
          );
          expect(draft.type, type);
          expect(draft.urgency, urgency);
          expect(draft.visibilityPreference, visibility);
        }
      }
    }
  });

  test('understands the English texts that earlier versions stored', () {
    const types = {
      'Medical emergency': IncidentType.medical,
      'Fire': IncidentType.fire,
      'Flood': IncidentType.flood,
      'Building collapse': IncidentType.buildingCollapse,
      'Violence or security threat': IncidentType.violence,
      'Missing or trapped person': IncidentType.missingOrTrapped,
      'Road incident': IncidentType.road,
      'Other emergency': IncidentType.other,
    };
    const urgencies = {
      'Life-threatening': IncidentUrgency.lifeThreatening,
      'High urgency': IncidentUrgency.high,
      'Needs help soon': IncidentUrgency.soon,
      'Information only': IncidentUrgency.information,
    };
    const visibilities = {
      'Share with authorised responders only':
          IncidentVisibility.authorisedResponders,
      'Share with nearby relay devices': IncidentVisibility.relayDevices,
      'Public safety alert if approved': IncidentVisibility.publicIfApproved,
    };
    for (final MapEntry(:key, :value) in types.entries) {
      expect(read(key, null, null).type, value);
    }
    for (final MapEntry(:key, :value) in urgencies.entries) {
      expect(read(null, key, null).urgency, value);
    }
    for (final MapEntry(:key, :value) in visibilities.entries) {
      expect(read(null, null, key).visibilityPreference, value);
    }
  });

  test('an unknown choice is never less urgent or more public', () {
    final draft = read('Volcano', 'Whenever', 'Everybody');
    expect(draft.type, IncidentType.other);
    expect(draft.urgency, IncidentUrgency.lifeThreatening);
    expect(draft.visibilityPreference, IncidentVisibility.authorisedResponders);
  });
}

import '../../../../core/identifiers/opaque_id.dart';
import '../../../../core/protocol/incident_payload.dart';

/// A report that is still being written. Null means that the person has not said
/// it. Nothing is filled in for them, because every answer gets signed.
class IncidentReportDraft {
  IncidentReportDraft({
    String? draftId,
    this.type,
    this.description = '',
    this.urgency,
    this.placeDescription = '',
    this.visibilityPreference = IncidentVisibility.authorisedResponders,
    DateTime? reportedAt,
    this.peopleAffected,
    this.isPeopleMinimum = false,
    this.hasInjuredOrTrapped,
    this.hasAccessibilityNeeds,
    this.hasImmediateHazard,
  }) : draftId = draftId ?? newOpaqueId('drf'),
       reportedAt = reportedAt ?? DateTime.now().toUtc();

  factory IncidentReportDraft.fromJson(Map<String, Object?> json) {
    final draftId = json['draftId'];
    return IncidentReportDraft(
      draftId: draftId is String && draftId.isNotEmpty ? draftId : null,
      type: _choice(json['type'], IncidentType.values),
      description: _stringValue(json['description'], ''),
      urgency: _choice(json['urgency'], IncidentUrgency.values),
      placeDescription: _stringValue(json['placeDescription'], ''),
      visibilityPreference:
          _choice(json['visibilityPreference'], IncidentVisibility.values) ??
          IncidentVisibility.authorisedResponders,
      reportedAt: _dateTimeValue(json['reportedAt']),
      peopleAffected: switch (json['peopleAffected']) {
        final num count => count.round(),
        _ => null,
      },
      isPeopleMinimum: _boolValue(json['isPeopleMinimum']) ?? false,
      hasInjuredOrTrapped: _boolValue(json['hasInjuredOrTrapped']),
      hasAccessibilityNeeds: _boolValue(json['hasAccessibilityNeeds']),
      hasImmediateHazard: _boolValue(json['hasImmediateHazard']),
    );
  }

  /// Links evidence to this draft. Opaque and never shown to the user.
  final String draftId;
  final IncidentType? type;
  final String description;
  final IncidentUrgency? urgency;

  /// Where it happened in the reporter's own words. Empty when not known.
  final String placeDescription;
  final IncidentVisibility visibilityPreference;
  final DateTime reportedAt;
  final int? peopleAffected;

  /// True when there can be more people than [peopleAffected].
  final bool isPeopleMinimum;
  final bool? hasInjuredOrTrapped;
  final bool? hasAccessibilityNeeds;
  final bool? hasImmediateHazard;

  Map<String, Object?> toJson() {
    return {
      'draftId': draftId,
      'type': type?.name,
      'description': description,
      'urgency': urgency?.name,
      'placeDescription': placeDescription,
      'visibilityPreference': visibilityPreference.name,
      'reportedAt': reportedAt.toUtc().toIso8601String(),
      'peopleAffected': peopleAffected,
      'isPeopleMinimum': isPeopleMinimum,
      'hasInjuredOrTrapped': hasInjuredOrTrapped,
      'hasAccessibilityNeeds': hasAccessibilityNeeds,
      'hasImmediateHazard': hasImmediateHazard,
    };
  }

  /// What can be taken back is a function, so that it can be null.
  IncidentReportDraft copyWith({
    IncidentType? type,
    String? description,
    IncidentUrgency? Function()? urgency,
    String? placeDescription,
    IncidentVisibility? visibilityPreference,
    DateTime? reportedAt,
    int? Function()? peopleAffected,
    bool? isPeopleMinimum,
    bool? Function()? hasInjuredOrTrapped,
    bool? Function()? hasAccessibilityNeeds,
    bool? Function()? hasImmediateHazard,
  }) {
    return IncidentReportDraft(
      draftId: draftId,
      type: type ?? this.type,
      description: description ?? this.description,
      urgency: urgency == null ? this.urgency : urgency(),
      placeDescription: placeDescription ?? this.placeDescription,
      visibilityPreference: visibilityPreference ?? this.visibilityPreference,
      reportedAt: reportedAt ?? this.reportedAt,
      peopleAffected: peopleAffected == null
          ? this.peopleAffected
          : peopleAffected(),
      isPeopleMinimum: isPeopleMinimum ?? this.isPeopleMinimum,
      hasInjuredOrTrapped: hasInjuredOrTrapped == null
          ? this.hasInjuredOrTrapped
          : hasInjuredOrTrapped(),
      hasAccessibilityNeeds: hasAccessibilityNeeds == null
          ? this.hasAccessibilityNeeds
          : hasAccessibilityNeeds(),
      hasImmediateHazard: hasImmediateHazard == null
          ? this.hasImmediateHazard
          : hasImmediateHazard(),
    );
  }

  static T? _choice<T extends Enum>(Object? value, List<T> choices) =>
      choices.asNameMap()[_earlierNames[value] ?? value];

  /// Drafts of earlier versions contain these texts instead of names.
  static const _earlierNames = {
    'Medical emergency': 'medical',
    'Fire': 'fire',
    'Flood': 'flood',
    'Building collapse': 'buildingCollapse',
    'Violence or security threat': 'violence',
    'Missing or trapped person': 'missingOrTrapped',
    'Road incident': 'road',
    'Other emergency': 'other',
    'Life-threatening': 'lifeThreatening',
    'High urgency': 'high',
    'Needs help soon': 'soon',
    'Information only': 'information',
    'Share with authorised responders only': 'authorisedResponders',
    'Share with nearby relay devices': 'relayDevices',
    'Public safety alert if approved': 'publicIfApproved',
  };

  static String _stringValue(Object? value, String fallback) {
    return value is String && value.isNotEmpty ? value : fallback;
  }

  static bool? _boolValue(Object? value) => value is bool ? value : null;

  static DateTime? _dateTimeValue(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}

import '../../../../core/identifiers/opaque_id.dart';
import '../../../../core/protocol/incident_payload.dart';

class IncidentReportDraft {
  IncidentReportDraft({
    String? draftId,
    this.type = IncidentType.medical,
    this.description = '',
    this.urgency = IncidentUrgency.lifeThreatening,
    this.placeDescription = '',
    this.visibilityPreference = IncidentVisibility.authorisedResponders,
    DateTime? reportedAt,
    this.peopleAffected = 2,
    this.hasInjuredOrTrapped = true,
    this.hasAccessibilityNeeds = false,
    this.hasImmediateHazard = true,
  }) : draftId = draftId ?? newOpaqueId('drf'),
       reportedAt = reportedAt ?? DateTime.now().toUtc();

  factory IncidentReportDraft.fromJson(Map<String, Object?> json) {
    final draftId = json['draftId'];
    return IncidentReportDraft(
      draftId: draftId is String && draftId.isNotEmpty ? draftId : null,
      type: _choice(json['type'], IncidentType.values, IncidentType.other),
      description: _stringValue(json['description'], ''),
      urgency: _choice(
        json['urgency'],
        IncidentUrgency.values,
        IncidentUrgency.lifeThreatening,
      ),
      placeDescription: _stringValue(json['placeDescription'], ''),
      visibilityPreference: _choice(
        json['visibilityPreference'],
        IncidentVisibility.values,
        IncidentVisibility.authorisedResponders,
      ),
      reportedAt: _dateTimeValue(json['reportedAt']),
      peopleAffected: _intValue(json['peopleAffected'], 2),
      hasInjuredOrTrapped: _boolValue(json['hasInjuredOrTrapped'], true),
      hasAccessibilityNeeds: _boolValue(json['hasAccessibilityNeeds'], false),
      hasImmediateHazard: _boolValue(json['hasImmediateHazard'], true),
    );
  }

  /// Links evidence to this draft. Opaque and never shown to the user.
  final String draftId;
  final IncidentType type;
  final String description;
  final IncidentUrgency urgency;

  /// Where it happened in the reporter's own words. Empty when not known.
  final String placeDescription;
  final IncidentVisibility visibilityPreference;
  final DateTime reportedAt;
  final int peopleAffected;
  final bool hasInjuredOrTrapped;
  final bool hasAccessibilityNeeds;
  final bool hasImmediateHazard;

  String get formattedReportedAt {
    final local = reportedAt.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$year-$month-$day $hour:$minute';
  }

  Map<String, Object?> toJson() {
    return {
      'draftId': draftId,
      'type': type.name,
      'description': description,
      'urgency': urgency.name,
      'placeDescription': placeDescription,
      'visibilityPreference': visibilityPreference.name,
      'reportedAt': reportedAt.toUtc().toIso8601String(),
      'peopleAffected': peopleAffected,
      'hasInjuredOrTrapped': hasInjuredOrTrapped,
      'hasAccessibilityNeeds': hasAccessibilityNeeds,
      'hasImmediateHazard': hasImmediateHazard,
    };
  }

  IncidentReportDraft copyWith({
    IncidentType? type,
    String? description,
    IncidentUrgency? urgency,
    String? placeDescription,
    IncidentVisibility? visibilityPreference,
    DateTime? reportedAt,
    int? peopleAffected,
    bool? hasInjuredOrTrapped,
    bool? hasAccessibilityNeeds,
    bool? hasImmediateHazard,
  }) {
    return IncidentReportDraft(
      draftId: draftId,
      type: type ?? this.type,
      description: description ?? this.description,
      urgency: urgency ?? this.urgency,
      placeDescription: placeDescription ?? this.placeDescription,
      visibilityPreference: visibilityPreference ?? this.visibilityPreference,
      reportedAt: reportedAt ?? this.reportedAt,
      peopleAffected: peopleAffected ?? this.peopleAffected,
      hasInjuredOrTrapped: hasInjuredOrTrapped ?? this.hasInjuredOrTrapped,
      hasAccessibilityNeeds:
          hasAccessibilityNeeds ?? this.hasAccessibilityNeeds,
      hasImmediateHazard: hasImmediateHazard ?? this.hasImmediateHazard,
    );
  }

  static T _choice<T extends Enum>(Object? value, List<T> choices, T fallback) {
    final name = _earlierNames[value] ?? value;
    return choices.firstWhere(
      (choice) => choice.name == name,
      orElse: () => fallback,
    );
  }

  /// Drafts of earlier versions contain these texts instead of names.
  static const _earlierNames = {
    'Medical emergency': 'medical',
    'Fire': 'fire',
    'Flood': 'flood',
    'Building collapse': 'buildingCollapse',
    'Violence or security threat': 'violence',
    'Missing or trapped person': 'missingOrTrapped',
    'Road incident': 'road',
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

  static int _intValue(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.round();
    return fallback;
  }

  static bool _boolValue(Object? value, bool fallback) {
    return value is bool ? value : fallback;
  }

  static DateTime? _dateTimeValue(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}

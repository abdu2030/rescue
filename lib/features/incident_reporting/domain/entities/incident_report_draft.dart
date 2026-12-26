import '../../../../core/identifiers/opaque_id.dart';

class IncidentReportDraft {
  IncidentReportDraft({
    String? draftId,
    this.type = 'Medical emergency',
    this.description = '',
    this.urgency = 'Life-threatening',
    this.locationMode = 'Use precise location',
    this.locationSource = 'Device GPS',
    this.locationAccuracyMeters = 18,
    this.visibilityPreference = 'Share with authorised responders only',
    DateTime? reportedAt,
    this.peopleAffected = 2,
    this.hasInjuredOrTrapped = true,
    this.hasAccessibilityNeeds = false,
    this.hasImmediateHazard = true,
  }) : draftId = draftId ?? newOpaqueId('drf'),
       reportedAt = reportedAt ?? _defaultReportedAt;

  factory IncidentReportDraft.fromJson(Map<String, Object?> json) {
    final draftId = json['draftId'];
    return IncidentReportDraft(
      draftId: draftId is String && draftId.isNotEmpty ? draftId : null,
      type: _stringValue(json['type'], 'Medical emergency'),
      description: _stringValue(json['description'], ''),
      urgency: _stringValue(json['urgency'], 'Life-threatening'),
      locationMode: _stringValue(json['locationMode'], 'Use precise location'),
      locationSource: _stringValue(json['locationSource'], 'Device GPS'),
      locationAccuracyMeters: _intValue(json['locationAccuracyMeters'], 18),
      visibilityPreference: _stringValue(
        json['visibilityPreference'],
        'Share with authorised responders only',
      ),
      reportedAt: _dateTimeValue(json['reportedAt']),
      peopleAffected: _intValue(json['peopleAffected'], 2),
      hasInjuredOrTrapped: _boolValue(json['hasInjuredOrTrapped'], true),
      hasAccessibilityNeeds: _boolValue(json['hasAccessibilityNeeds'], false),
      hasImmediateHazard: _boolValue(json['hasImmediateHazard'], true),
    );
  }

  static final DateTime _defaultReportedAt = DateTime.utc(2026, 8, 7, 9);

  /// Links evidence to this draft. Opaque and never shown to the user.
  final String draftId;
  final String type;
  final String description;
  final String urgency;
  final String locationMode;
  final String locationSource;
  final int locationAccuracyMeters;
  final String visibilityPreference;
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
      'type': type,
      'description': description,
      'urgency': urgency,
      'locationMode': locationMode,
      'locationSource': locationSource,
      'locationAccuracyMeters': locationAccuracyMeters,
      'visibilityPreference': visibilityPreference,
      'reportedAt': reportedAt.toUtc().toIso8601String(),
      'peopleAffected': peopleAffected,
      'hasInjuredOrTrapped': hasInjuredOrTrapped,
      'hasAccessibilityNeeds': hasAccessibilityNeeds,
      'hasImmediateHazard': hasImmediateHazard,
    };
  }

  IncidentReportDraft copyWith({
    String? type,
    String? description,
    String? urgency,
    String? locationMode,
    String? locationSource,
    int? locationAccuracyMeters,
    String? visibilityPreference,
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
      locationMode: locationMode ?? this.locationMode,
      locationSource: locationSource ?? this.locationSource,
      locationAccuracyMeters:
          locationAccuracyMeters ?? this.locationAccuracyMeters,
      visibilityPreference: visibilityPreference ?? this.visibilityPreference,
      reportedAt: reportedAt ?? this.reportedAt,
      peopleAffected: peopleAffected ?? this.peopleAffected,
      hasInjuredOrTrapped: hasInjuredOrTrapped ?? this.hasInjuredOrTrapped,
      hasAccessibilityNeeds:
          hasAccessibilityNeeds ?? this.hasAccessibilityNeeds,
      hasImmediateHazard: hasImmediateHazard ?? this.hasImmediateHazard,
    );
  }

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

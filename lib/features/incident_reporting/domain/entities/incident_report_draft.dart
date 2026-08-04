class IncidentReportDraft {
  const IncidentReportDraft({
    this.type = 'Medical emergency',
    this.urgency = 'Life-threatening',
    this.locationMode = 'Use precise location',
    this.peopleAffected = 2,
    this.hasInjuredOrTrapped = true,
    this.hasAccessibilityNeeds = false,
    this.hasImmediateHazard = true,
    this.hasVoiceNote = true,
    this.hasPhoto = false,
    this.hasVideo = false,
  });

  final String type;
  final String urgency;
  final String locationMode;
  final int peopleAffected;
  final bool hasInjuredOrTrapped;
  final bool hasAccessibilityNeeds;
  final bool hasImmediateHazard;
  final bool hasVoiceNote;
  final bool hasPhoto;
  final bool hasVideo;

  List<String> get attachmentLabels => [
    if (hasVoiceNote) 'Voice note, compressed',
    if (hasPhoto) 'Photo, 1.8 MB',
    if (hasVideo) 'Short video, delayed until details are forwarded',
  ];

  IncidentReportDraft copyWith({
    String? type,
    String? urgency,
    String? locationMode,
    int? peopleAffected,
    bool? hasInjuredOrTrapped,
    bool? hasAccessibilityNeeds,
    bool? hasImmediateHazard,
    bool? hasVoiceNote,
    bool? hasPhoto,
    bool? hasVideo,
  }) {
    return IncidentReportDraft(
      type: type ?? this.type,
      urgency: urgency ?? this.urgency,
      locationMode: locationMode ?? this.locationMode,
      peopleAffected: peopleAffected ?? this.peopleAffected,
      hasInjuredOrTrapped: hasInjuredOrTrapped ?? this.hasInjuredOrTrapped,
      hasAccessibilityNeeds:
          hasAccessibilityNeeds ?? this.hasAccessibilityNeeds,
      hasImmediateHazard: hasImmediateHazard ?? this.hasImmediateHazard,
      hasVoiceNote: hasVoiceNote ?? this.hasVoiceNote,
      hasPhoto: hasPhoto ?? this.hasPhoto,
      hasVideo: hasVideo ?? this.hasVideo,
    );
  }
}

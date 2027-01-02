import '../../../../core/identifiers/short_code.dart';
import '../../../../core/protocol/delivery_receipt.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';

/// What the report says now, with all corrections applied. Null means that the
/// person never said it.
class IncidentDetails {
  const IncidentDetails({
    this.typeCode,
    this.urgency,
    this.mobility,
    this.place = const ReportedPlace(),
    this.description = '',
    this.peopleAffected,
    this.isPeopleMinimum = false,
    this.hasInjuredOrTrapped,
    this.hasAccessibilityNeeds,
    this.hasImmediateHazard,
  });

  /// The kind of emergency, as in the protocol. An SOS begins without one.
  final String? typeCode;

  /// Only a report has it. An SOS is always urgent.
  final IncidentUrgency? urgency;

  /// Only an SOS asks for it.
  final PersonMobility? mobility;
  final ReportedPlace place;
  final String description;
  final int? peopleAffected;

  /// True when there can be more people than [peopleAffected].
  final bool isPeopleMinimum;
  final bool? hasInjuredOrTrapped;
  final bool? hasAccessibilityNeeds;
  final bool? hasImmediateHazard;

  IncidentDetails copyWith({
    String? typeCode,
    IncidentUrgency? urgency,
    PersonMobility? mobility,
    ReportedPlace? place,
    String? description,
    int? peopleAffected,
    bool? isPeopleMinimum,
    bool? hasInjuredOrTrapped,
    bool? hasAccessibilityNeeds,
    bool? hasImmediateHazard,
  }) => IncidentDetails(
    typeCode: typeCode ?? this.typeCode,
    urgency: urgency ?? this.urgency,
    mobility: mobility ?? this.mobility,
    place: place ?? this.place,
    description: description ?? this.description,
    peopleAffected: peopleAffected ?? this.peopleAffected,
    isPeopleMinimum: isPeopleMinimum ?? this.isPeopleMinimum,
    hasInjuredOrTrapped: hasInjuredOrTrapped ?? this.hasInjuredOrTrapped,
    hasAccessibilityNeeds: hasAccessibilityNeeds ?? this.hasAccessibilityNeeds,
    hasImmediateHazard: hasImmediateHazard ?? this.hasImmediateHazard,
  );

  /// True when the person has said nothing about [field].
  bool isUnsaid(IncidentField field) => switch (field) {
    IncidentField.type => typeCode == null,
    IncidentField.urgency => urgency == null,
    IncidentField.mobility => mobility == null,
    IncidentField.place => place.isUnsaid,
    IncidentField.description => description.isEmpty,
    IncidentField.peopleAffected => peopleAffected == null,
    IncidentField.injuredOrTrapped => hasInjuredOrTrapped == null,
    IncidentField.accessibilityNeeds => hasAccessibilityNeeds == null,
    IncidentField.immediateHazard => hasImmediateHazard == null,
  };

  /// The fields in which [other] differs.
  Set<IncidentField> differences(IncidentDetails other) => {
    if (typeCode != other.typeCode) IncidentField.type,
    if (urgency != other.urgency) IncidentField.urgency,
    if (mobility != other.mobility) IncidentField.mobility,
    if (place != other.place) IncidentField.place,
    if (description.trim() != other.description.trim())
      IncidentField.description,
    if (peopleAffected != other.peopleAffected) IncidentField.peopleAffected,
    if (hasInjuredOrTrapped != other.hasInjuredOrTrapped)
      IncidentField.injuredOrTrapped,
    if (hasAccessibilityNeeds != other.hasAccessibilityNeeds)
      IncidentField.accessibilityNeeds,
    if (hasImmediateHazard != other.hasImmediateHazard)
      IncidentField.immediateHazard,
  };
}

enum IncidentField {
  type,
  urgency,
  mobility,
  place,
  description,
  peopleAffected,
  injuredOrTrapped,
  accessibilityNeeds,
  immediateHazard,
}

/// A receipt that was checked before it was stored.
class CheckedReceipt {
  const CheckedReceipt({
    required this.state,
    required this.signedAt,
    required this.receivedAt,
    this.reason,
  });

  final ReceiptState state;

  /// By the clock of the signer, which can be wrong.
  final DateTime signedAt;

  /// By the clock of this phone.
  final DateTime receivedAt;
  final RefusalReason? reason;

  /// The time to show. It cannot be before the message was saved or after the
  /// receipt arrived, whatever the signer's clock says.
  DateTime happenedAt(DateTime messageSavedAt) {
    if (signedAt.isAfter(receivedAt)) return receivedAt;
    if (signedAt.isBefore(messageSavedAt)) return messageSavedAt;
    return signedAt;
  }
}

enum IncidentUpdateKind {
  created,

  /// Says something that the report did not say before.
  added,
  corrected,
  cancelled,
}

/// What is proven about the way of one signed message.
class ProvenWay {
  const ProvenWay({
    required this.expiresAt,
    required ReceiptState state,
    this.receipts = const [],
  }) : _state = state;

  final DateTime expiresAt;
  final ReceiptState _state;
  final List<CheckedReceipt> receipts;

  /// How many different phones signed that they carry it.
  int get carrierCount =>
      receipts.where((receipt) => receipt.state == ReceiptState.relayed).length;

  /// Expiry only matters while nobody who can help has the message.
  ReceiptState stateAt(DateTime now) => switch (_state) {
    ReceiptState.queued ||
    ReceiptState.failed ||
    ReceiptState.relayed ||
    ReceiptState.uploaded when !now.isBefore(expiresAt) => ReceiptState.expired,
    _ => _state,
  };
}

/// One signed message about an incident, and what is proven about its way.
class IncidentUpdate extends ProvenWay {
  const IncidentUpdate({
    required this.kind,
    required this.savedAt,
    required super.expiresAt,
    required super.state,
    super.receipts,
    this.failedAt,
    this.failure,
    this.changedFields = const {},
    this.cancellationReason,
  });

  final IncidentUpdateKind kind;
  final DateTime savedAt;
  final DateTime? failedAt;
  final PassOnFailure? failure;

  /// What an addition or a correction changed.
  final Set<IncidentField> changedFields;
  final CancellationReason? cancellationReason;
}

/// A photo or recording of a report. It leaves after the report.
class TrackedFile {
  const TrackedFile({required this.kind, required this.bytes, this.way});

  /// Such as photo or voiceNote, as in the evidence of a report.
  final String kind;
  final int bytes;

  /// Null until the report itself is on another phone. A receipt proves that a
  /// phone has the whole file.
  final ProvenWay? way;
}

/// An SOS or report that was written on this phone.
class TrackedIncident {
  const TrackedIncident({
    required this.incidentId,
    required this.isSos,
    required this.isExercise,
    required this.details,
    required this.updates,
    required this.canBeRemoved,
    this.startedAt,
    this.waitsUntil,
    this.files = const [],
  });

  final String incidentId;
  final bool isSos;

  final bool isExercise;

  /// When the person began to write it. An SOS has no draft.
  final DateTime? startedAt;
  final IncidentDetails details;

  /// Oldest first. The first one is the SOS or report itself.
  final List<IncidentUpdate> updates;
  final List<TrackedFile> files;

  /// True until the first attempt to pass it on. Then another phone may have it
  /// and only a signed cancellation can follow it.
  final bool canBeRemoved;

  /// When a report may leave this phone that came after too many others. Null
  /// for an SOS, and once somebody was asked to carry it.
  final DateTime? waitsUntil;

  /// What the report does not say yet.
  List<IncidentField> get unsaidFields => [
    for (final field in _fields)
      if (details.isUnsaid(field)) field,
  ];

  List<IncidentField> get saidFields => [
    for (final field in _fields)
      if (!details.isUnsaid(field)) field,
  ];

  Iterable<IncidentField> get _fields => IncidentField.values.where(
    (field) => switch (field) {
      IncidentField.urgency => !isSos,
      IncidentField.mobility => isSos,
      _ => true,
    },
  );

  String get shortCode => shortCodeFor(incidentId);
  String? get typeCode => details.typeCode;

  DateTime get savedAt => updates.first.savedAt;

  IncidentUpdate? get cancellation {
    for (final update in updates) {
      if (update.kind == IncidentUpdateKind.cancelled) return update;
    }
    return null;
  }

  ReceiptState stateAt(DateTime now) => cancellation != null
      ? ReceiptState.cancelled
      : updates.first.stateAt(now);

  /// A file has no way of its own any more once its report has ended.
  ReceiptState fileStateAt(TrackedFile file, DateTime now) =>
      switch (stateAt(now)) {
        final state &&
            (ReceiptState.cancelled ||
                ReceiptState.expired ||
                ReceiptState.rejected) =>
          state,
        _ => file.way?.stateAt(now) ?? ReceiptState.queued,
      };

  /// True when somebody has the report, but not yet everything that it says on
  /// this phone.
  bool isCorrectionBehind(DateTime now) {
    final reached = _distance(updates.first.stateAt(now));
    return updates.any(
      (update) =>
          (update.kind == IncidentUpdateKind.corrected ||
              update.kind == IncidentUpdateKind.added) &&
          _distance(update.stateAt(now)) < reached,
    );
  }

  static int _distance(ReceiptState state) => switch (state) {
    ReceiptState.relayed || ReceiptState.uploaded => 1,
    ReceiptState.received ||
    ReceiptState.acknowledged ||
    ReceiptState.verified ||
    ReceiptState.rejected => 2,
    _ => 0,
  };

  /// An SOS that nobody ended, and that is not too old.
  bool isActiveSos(DateTime now) =>
      isSos && canBeChanged(now) && stateAt(now) != ReceiptState.expired;

  bool canBeChanged(DateTime now) => switch (stateAt(now)) {
    ReceiptState.cancelled || ReceiptState.rejected => false,
    _ => true,
  };
}

/// A report that the person has not submitted.
class UnfinishedReport {
  const UnfinishedReport({
    required this.draftId,
    required this.typeCode,
    required this.changedAt,
  });

  final String draftId;

  /// Null while the person has not said what happened.
  final String? typeCode;
  final DateTime changedAt;
}

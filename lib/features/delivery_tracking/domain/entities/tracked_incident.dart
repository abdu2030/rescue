import '../../../../core/identifiers/short_code.dart';
import '../../../../core/protocol/delivery_receipt.dart';
import '../../../../core/protocol/incident_payload.dart';
import '../../../../core/protocol/receipt_state.dart';

/// What the report says now, with all corrections applied. Null means that the
/// person never said it.
class IncidentDetails {
  const IncidentDetails({
    this.place = '',
    this.description = '',
    this.peopleAffected,
    this.hasInjuredOrTrapped,
    this.hasAccessibilityNeeds,
    this.hasImmediateHazard,
  });

  final String place;
  final String description;
  final int? peopleAffected;
  final bool? hasInjuredOrTrapped;
  final bool? hasAccessibilityNeeds;
  final bool? hasImmediateHazard;

  IncidentDetails copyWith({
    String? place,
    String? description,
    int? peopleAffected,
    bool? hasInjuredOrTrapped,
    bool? hasAccessibilityNeeds,
    bool? hasImmediateHazard,
  }) => IncidentDetails(
    place: place ?? this.place,
    description: description ?? this.description,
    peopleAffected: peopleAffected ?? this.peopleAffected,
    hasInjuredOrTrapped: hasInjuredOrTrapped ?? this.hasInjuredOrTrapped,
    hasAccessibilityNeeds: hasAccessibilityNeeds ?? this.hasAccessibilityNeeds,
    hasImmediateHazard: hasImmediateHazard ?? this.hasImmediateHazard,
  );

  /// The fields in which [other] differs.
  Set<IncidentField> differences(IncidentDetails other) => {
    if (place.trim() != other.place.trim()) IncidentField.place,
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

enum IncidentUpdateKind { created, corrected, cancelled }

/// One signed message about an incident, and what is proven about its way.
class IncidentUpdate {
  const IncidentUpdate({
    required this.kind,
    required this.savedAt,
    required this.expiresAt,
    required ReceiptState state,
    this.receipts = const [],
    this.failedAt,
    this.failure,
    this.changedFields = const {},
    this.cancellationReason,
  }) : _state = state;

  final IncidentUpdateKind kind;
  final DateTime savedAt;
  final DateTime expiresAt;
  final ReceiptState _state;
  final List<CheckedReceipt> receipts;
  final DateTime? failedAt;
  final PassOnFailure? failure;

  /// What a correction changed.
  final Set<IncidentField> changedFields;
  final CancellationReason? cancellationReason;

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

/// An SOS or report that was written on this phone.
class TrackedIncident {
  const TrackedIncident({
    required this.incidentId,
    required this.isSos,
    required this.isExercise,
    required this.details,
    required this.updates,
    required this.canBeRemoved,
    this.typeCode,
    this.startedAt,
  });

  final String incidentId;
  final bool isSos;

  /// The kind of emergency, as in the protocol. Null for an SOS.
  final String? typeCode;
  final bool isExercise;

  /// When the person began to write it. An SOS has no draft.
  final DateTime? startedAt;
  final IncidentDetails details;

  /// Oldest first. The first one is the SOS or report itself.
  final List<IncidentUpdate> updates;

  /// True until the first attempt to pass it on. Then another phone may have it
  /// and only a signed cancellation can follow it.
  final bool canBeRemoved;

  String get shortCode => shortCodeFor(incidentId);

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

  /// True when somebody has the report, but not yet everything that it says on
  /// this phone.
  bool isCorrectionBehind(DateTime now) {
    final reached = _distance(updates.first.stateAt(now));
    return updates.any(
      (update) =>
          update.kind == IncidentUpdateKind.corrected &&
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

  bool canBeChanged(DateTime now) => switch (stateAt(now)) {
    ReceiptState.cancelled || ReceiptState.rejected => false,
    _ => true,
  };
}

/// A report that the person has not submitted.
class UnfinishedReport {
  const UnfinishedReport({required this.changedAt});

  final DateTime changedAt;
}

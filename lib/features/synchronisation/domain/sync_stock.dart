import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../assignments/domain/assignment.dart';
import '../../shared_incidents/domain/incident_change.dart';
import 'sync_page.dart';
import 'sync_push.dart';

/// Something that a person tells an organisation.
class NewCommand {
  const NewCommand({
    required this.accountId,
    required this.organisationId,
    this.regionId,
    this.subject,
    required this.payloadType,
    required this.trustLevel,
    required this.payload,
  });

  /// "I can help" for a time, or not any more when [lasts] is zero. Whoever has
  /// areas says it for each one of them.
  NewCommand.availability({
    required this.accountId,
    required this.organisationId,
    this.regionId,
    required Duration lasts,
  }) : subject = 'availability/$organisationId/${regionId ?? ''}',
       payloadType = PayloadType.availabilityChanged,
       // Enough for everybody. Nobody has to claim more.
       trustLevel = SenderTrustLevel.verifiedVolunteer,
       payload = {'accountId': accountId, 'availableMinutes': lasts.inMinutes};

  /// What somebody says about an emergency. It never takes the place of another
  /// one, also not before it left.
  NewCommand.incidentChange(
    IncidentChange change, {
    required this.organisationId,
    this.regionId,
  }) : accountId = change.accountId,
       subject = null,
       payloadType = PayloadType.incidentChanged,
       trustLevel = SenderTrustLevel.verifiedVolunteer,
       payload = change.toJson();

  /// How long the server may take it.
  static const lifetime = Duration(hours: 72);

  final String accountId;
  final String organisationId;
  final String? regionId;

  /// Only for this phone. Something newer about the same replaces what nobody
  /// has yet. Null when it is only about itself.
  final String? subject;
  final String payloadType;
  final SenderTrustLevel trustLevel;
  final Map<String, Object?> payload;
}

/// A command that the server has not answered for good.
class WaitingCommand {
  const WaitingCommand(this.message, {required this.leavesAt});

  final SignedMessage message;

  /// Later than now when the server could do nothing with it before.
  final DateTime leavesAt;

  String get id => message.envelope.messageId;
}

enum CommandState {
  /// Nobody confirmed it. Only this phone may have it.
  queued,

  /// The server signed that it has it.
  received,

  /// It will never be taken.
  refused,
}

/// Something that the person told, with what became of it.
class ToldCommand {
  const ToldCommand({
    required this.id,
    required this.organisationId,
    this.regionId,
    required this.payloadType,
    required this.payload,
    required this.writtenAt,
    required this.expiresAt,
    required this.hasLeft,
    required this.state,
    this.refusal,
    this.receivedAt,
  });

  final String id;
  final String organisationId;
  final String? regionId;
  final String payloadType;
  final Map<String, Object?> payload;

  /// On the clock of this phone.
  final DateTime writtenAt;
  final DateTime expiresAt;

  /// From the first attempt on, the server may have it.
  final bool hasLeft;
  final CommandState state;

  /// What the server said, also when the phone tries again.
  final CommandRefusal? refusal;

  /// On the clock of the server.
  final DateTime? receivedAt;

  /// Nobody confirmed it in time, so the server would not take it any more.
  bool isTooOld(DateTime now) =>
      state == CommandState.queued && !expiresAt.isAfter(now);
}

/// Up to where this phone knows what is new in one organisation.
class SyncBookmark {
  const SyncBookmark({
    required this.cursor,
    required this.fetchedAt,
    required this.isComplete,
  });

  final String cursor;

  /// On the clock of this phone.
  final DateTime fetchedAt;

  /// False while the server has more.
  final bool isComplete;
}

/// What waits for the server, and what came from there, in the storage of this
/// phone.
abstract interface class SyncStock {
  /// Fires when there may be something new to send.
  Stream<void> get changes;

  /// Signs and stores all of them or none.
  Future<void> write(List<NewCommand> commands);

  /// The oldest first.
  Future<List<WaitingCommand>> waiting(String accountId);

  /// The latest about each subject.
  Future<List<ToldCommand>> told(String accountId);

  /// What the person was asked to do, the newest first. Whether they may still see
  /// it depends on their authorisation, which is not known here.
  Future<List<Assignment>> assignments(String accountId);

  /// What anybody was asked to do, as far as this phone has it. The server gives
  /// those of others only to whoever leads.
  Future<List<Assignment>> allAssignments();

  /// Everything that was said about emergencies and counts, also what only this
  /// person said and nobody confirmed yet. As for [assignments], it does not
  /// know whether they may still see it.
  Future<List<SaidChange>> incidentChanges(String accountId);

  /// Call it before they leave. From then on the server may have them.
  Future<void> haveLeft(Iterable<String> ids);

  Future<void> keepResults(List<CommandResult> results);

  /// The server can do nothing with it now. It gets another try later.
  Future<void> putOff(String id);

  /// Returns false when it has left, because the server may have it then.
  Future<bool> takeBack(String id);

  Future<SyncBookmark?> bookmark(String accountId, String organisationId);

  /// Stores the changes together with their cursor. Does nothing when something
  /// else was stored since the question, which began [after].
  Future<void> keepPage(
    SyncPage page, {
    required String accountId,
    required String organisationId,
    required String? after,
  });

  /// Deletes what came from other organisations, or for another person. Nobody
  /// is signed in when [accountId] is null. What waits stays.
  ///
  /// [serverTime] is about now on the clock of the server. By the clock of this
  /// phone, what waits could look old when somebody set it wrong.
  Future<void> keepOnly(
    String? accountId,
    Iterable<String> organisationIds, {
    DateTime? serverTime,
  });

  /// Deletes also what waits. The key that signed it does not count any more.
  Future<void> forgetAll();
}

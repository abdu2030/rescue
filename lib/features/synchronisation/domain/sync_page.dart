import '../../../core/security/server_keys.dart';
import 'signed_answer.dart';

/// What is new about one subject. It replaces all that the phone has about it.
sealed class SyncChange {
  const SyncChange(this.subject);

  final String subject;
}

class SubjectChanged extends SyncChange {
  const SubjectChanged(
    super.subject, {
    required this.accountId,
    required this.writtenAt,
    required this.message,
  });

  /// Who wrote it, as the server proved it.
  final String accountId;

  /// On the clock of the server.
  final DateTime writtenAt;

  /// The signed command in the compact form, as base64url. It is not read here:
  /// one that this version does not know must not stop all others.
  final String message;
}

class SubjectRemoved extends SyncChange {
  const SubjectRemoved(super.subject);
}

/// What is new in an organisation since the last time. See
/// `docs/protocol/synchronisation-v1.md`.
class SyncPage {
  const SyncPage({
    required this.changes,
    required this.cursor,
    required this.hasMore,
    required this.startsAgain,
    required this.serverTime,
  });

  static const path = ['api', 'mobile', 'sync', 'pull'];

  /// In their order.
  final List<SyncChange> changes;

  /// What the phone sends the next time. It must be stored together with the
  /// [changes], or some of them could be missed.
  final String cursor;

  /// Whether to ask again at once.
  final bool hasMore;

  /// Whether the server begins from the start. What the phone has and does not get
  /// again until [hasMore] is false is gone.
  final bool startsAgain;
  final DateTime serverTime;

  /// What to ask for. [after] is the last [cursor], and null the first time.
  static Map<String, String> question(String organisationId, {String? after}) =>
      {'type': 'sync.pull.v1', 'organisation': organisationId, 'after': ?after};

  /// Throws [FormatException] for everything that the server did not sign as its
  /// answer to this question.
  static Future<SyncPage> read(
    Object? json, {
    required ServerKeys keys,
    required String deviceId,
    required String organisationId,
    String? after,
  }) async {
    final answer = await readSignedAnswer(
      json,
      type: 'sync.pull.answer.v1',
      keys: keys,
      deviceId: deviceId,
    );
    if (answer case {
      'organisationId': final String of,
      'after': final String? since,
      'serverTime': final String serverTime,
      'startsAgain': final bool startsAgain,
      'changes': final List<Object?> changes,
      'cursor': final String cursor,
      'hasMore': final bool hasMore,
    } when of == organisationId && since == after) {
      return SyncPage(
        changes: [for (final change in changes) _changeIn(change)],
        cursor: cursor,
        hasMore: hasMore,
        startsAgain: startsAgain,
        serverTime: DateTime.parse(serverTime).toUtc(),
      );
    }
    throw const FormatException('This is no answer to the question.');
  }

  static SyncChange _changeIn(Object? json) => switch (json) {
    {
      'subject': final String subject,
      'accountId': final String accountId,
      'writtenAt': final String writtenAt,
      'message': final String message,
    } =>
      SubjectChanged(
        subject,
        accountId: accountId,
        writtenAt: DateTime.parse(writtenAt).toUtc(),
        message: message,
      ),
    {'subject': final String subject, 'removed': true} => SubjectRemoved(
      subject,
    ),
    _ => throw const FormatException('The answer has an unknown change.'),
  };
}

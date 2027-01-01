import 'dart:convert';

import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/envelope_signing.dart';
import '../../../core/security/server_keys.dart';
import 'record_contents.dart';

/// What is new about one subject.
sealed class RecordChange {
  const RecordChange(this.subject);

  final String subject;
}

/// A record that this phone checked. It replaces what the phone has.
class RecordPublished extends RecordChange {
  const RecordPublished(
    super.subject, {
    required this.payloadType,
    required this.message,
  });

  final String payloadType;

  /// In the compact form, as base64url.
  final String message;
}

class RecordRemoved extends RecordChange {
  const RecordRemoved(super.subject);
}

/// A record that is not good, or of a kind that this version does not know. What
/// the phone has stays.
class RecordNotRead extends RecordChange {
  const RecordNotRead(super.subject);
}

/// What is new for everybody since the last time. See
/// `docs/protocol/public-records-v1.md`.
class RecordsPage {
  const RecordsPage({
    required this.changes,
    required this.cursor,
    required this.hasMore,
    required this.startsAgain,
    this.serverKeys,
  });

  static const path = ['api', 'mobile', 'reference'];

  /// In their order.
  final List<RecordChange> changes;

  /// What the phone sends the next time. It must be stored together with the
  /// [changes], or some of them could be missed.
  final String cursor;

  /// Whether to ask again at once.
  final bool hasMore;

  /// Whether the server begins from the start. What the phone has and does not get
  /// again until [hasMore] is false is gone.
  final bool startsAgain;

  /// Other servers that the built-in one named, with the message that says so.
  final ({NamedServers named, String message})? serverKeys;

  /// What to ask for. [after] is the last [cursor], and null the first time.
  static Map<String, String> question({String? after}) => {
    'type': 'public.records.pull.v1',
    'after': ?after,
  };

  /// Throws [FormatException] for everything that no server of [keys] signed as
  /// its answer to this question. A record that is not good is a
  /// [RecordNotRead], because it must not hold up the others.
  static Future<RecordsPage> read(
    Object? json, {
    required ServerKeys keys,
    required bool isExercise,
    required String? after,
  }) async {
    if (json case {
      'answer':
          {
            'type': 'public.records.answer.v1',
            'after': final String? since,
            'startsAgain': final bool startsAgain,
            'changes': final List<Object?> changes,
            'cursor': final String cursor,
            'hasMore': final bool hasMore,
          } &&
          final Map<String, Object?> answer,
      'signature': final Object? signature,
    } when since == after) {
      // Before the signature counts, because it may be from one of them.
      final serverKeys = await _serverKeysIn(
        json['serverKeys'],
        keys: keys,
        isExercise: isExercise,
      );
      final believed = keys.after(serverKeys?.named);
      final signer = await signerOf(
        answer,
        EnvelopeSignature.fromJson(signature),
      );
      if (believed.believes(signer)) {
        final read = <RecordChange>[];
        for (final change in changes) {
          read.add(
            await _changeIn(change, keys: believed, isExercise: isExercise),
          );
          // Signatures take time. A person who touches the SOS key meanwhile must
          // not have to wait for all of them.
          await Future<void>.delayed(Duration.zero);
        }
        return RecordsPage(
          changes: read,
          cursor: cursor,
          hasMore: hasMore,
          startsAgain: startsAgain,
          serverKeys: serverKeys,
        );
      }
    }
    throw const FormatException('This is no answer of the server.');
  }

  /// Only the built-in server can name others.
  static Future<({NamedServers named, String message})?> _serverKeysIn(
    Object? text, {
    required ServerKeys keys,
    required bool isExercise,
  }) async {
    if (text is! String) return null;
    final message = await _recordIn(
      text,
      keys: ServerKeys(keys.builtIn),
      isExercise: isExercise,
    );
    if (message?.envelope.payloadType != PayloadType.serverKeys) return null;
    return switch (ServerKeys.namedIn(message!)) {
      final named? => (named: named, message: text),
      null => null,
    };
  }

  static Future<RecordChange> _changeIn(
    Object? json, {
    required ServerKeys keys,
    required bool isExercise,
  }) async {
    switch (json) {
      case {'subject': final String subject, 'removed': true}:
        return RecordRemoved(subject);
      case {'subject': final String subject, 'message': final String text}:
        final message = await _recordIn(
          text,
          keys: keys,
          isExercise: isExercise,
        );
        return message == null ||
                recordSubject(message.envelope.payloadType, message.payload) !=
                    subject
            ? RecordNotRead(subject)
            : RecordPublished(
                subject,
                payloadType: message.envelope.payloadType,
                message: text,
              );
      default:
        throw const FormatException('The answer has an unknown change.');
    }
  }

  /// Null when it is not a message that one of [keys] signed for everybody.
  static Future<SignedMessage?> _recordIn(
    String text, {
    required ServerKeys keys,
    required bool isExercise,
  }) async {
    try {
      final message = decodeCompact(
        base64Url.decode(base64Url.normalize(text)),
      );
      final (:envelope, :payload) = message;
      final isRecord =
          keys.believes(envelope.senderId) &&
          envelope.hasRightAudience &&
          envelope.encryptionMode == 'none' &&
          envelope.claimedTrustLevel == SenderTrustLevel.organisation &&
          // Practice and real use never mix.
          envelope.isExercise == isExercise &&
          payload is Map &&
          (envelope.content['audience']! as Map)['regionId'] ==
              payload['regionId'] &&
          envelope.matchesPayload(payload) &&
          await hasValidSignature(envelope);
      return isRecord ? message : null;
    } on Object {
      // Nonsense from outside is no record, and no reason to stop.
      return null;
    }
  }
}

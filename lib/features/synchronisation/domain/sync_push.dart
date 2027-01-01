import 'dart:convert';

import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/message_envelope.dart';
import '../../../core/security/server_keys.dart';
import 'signed_answer.dart';

/// Why the server did not take a command.
enum CommandRefusal {
  /// It is broken, or another one had its number. It will never be taken.
  notValid,

  /// The role is not enough, or the person is no member any more.
  notAllowed,

  /// It expired before it arrived.
  tooOld,

  /// The server may be older than this app, so it is worth trying again later.
  /// Also for every reason that this version does not know.
  notKnown,
}

/// What became of one command.
sealed class CommandResult {
  const CommandResult(this.commandId);

  final String commandId;
}

class CommandAccepted extends CommandResult {
  const CommandAccepted(super.commandId, this.at);

  /// On the clock of the server, the first time that it arrived.
  final DateTime at;
}

class CommandRefused extends CommandResult {
  const CommandRefused(super.commandId, this.reason);

  final CommandRefusal reason;
}

/// What a registered phone tells its organisations at once. See
/// `docs/protocol/synchronisation-v1.md`.
class SyncPush {
  SyncPush(this.id, Iterable<SignedMessage> commands)
    : _commands = [
        for (final command in commands)
          (
            id: command.envelope.messageId,
            text: base64Url.encode(encodeCompact(command)).replaceAll('=', ''),
          ),
      ];

  static const mostCommands = 20;
  static const path = ['api', 'mobile', 'sync', 'push'];

  final String id;
  final List<({String id, String text})> _commands;

  /// With the time that the clock of this phone shows now. The server needs it to
  /// see how long ago each command was written.
  Map<String, Object?> toJson(DateTime sentAt) => {
    'type': 'sync.push.v1',
    'pushId': id,
    'sentAt': protocolTimestamp(sentAt),
    'commands': [
      for (final command in _commands)
        {'commandId': command.id, 'message': command.text},
    ],
  };

  /// One result for each command, in the same order.
  ///
  /// Throws [FormatException] for everything that the server did not sign as its
  /// answer to this push. Then nobody knows what became of the commands.
  Future<List<CommandResult>> readAnswer(
    Object? json, {
    required ServerKeys keys,
    required String deviceId,
  }) async {
    final answer = await readSignedAnswer(
      json,
      type: 'sync.push.answer.v1',
      keys: keys,
      deviceId: deviceId,
    );
    if (answer case {
      'pushId': final String pushId,
      'results': final List<Object?> results,
    } when pushId == id && results.length == _commands.length) {
      return [
        for (final (i, command) in _commands.indexed)
          _resultIn(results[i], command.id),
      ];
    }
    throw const FormatException('This is no answer to the push.');
  }

  static CommandResult _resultIn(Object? json, String id) => switch (json) {
    {'commandId': final String of, 'outcome': 'accepted', 'at': final String at}
        when of == id =>
      CommandAccepted(id, DateTime.parse(at).toUtc()),
    {
      'commandId': final String of,
      'outcome': 'refused',
      'reason': final String reason,
    }
        when of == id =>
      CommandRefused(
        id,
        CommandRefusal.values.asNameMap()[reason] ?? CommandRefusal.notKnown,
      ),
    _ => throw const FormatException('The answer has an unknown result.'),
  };
}

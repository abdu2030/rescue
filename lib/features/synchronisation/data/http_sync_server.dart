import 'dart:io';

import '../../../core/network/server_connection.dart';
import '../../../core/security/server_keys.dart';
import '../../account/domain/account_keeper.dart';
import '../../account/domain/account_server.dart';
import '../domain/sync_page.dart';
import '../domain/sync_push.dart';
import '../domain/sync_server.dart';

class HttpSyncServer implements SyncServer {
  HttpSyncServer(
    this._connection, {
    required ServerKeys keys,
    DateTime Function() clock = DateTime.now,
  }) : _keys = keys,
       _clock = clock;

  final ServerConnection _connection;
  final ServerKeys _keys;
  final DateTime Function() _clock;

  @override
  Future<List<CommandResult>> push(PhoneAccount account, SyncPush push) =>
      _believed(() async {
        final answer = await _ask(
          'POST',
          SyncPush.path,
          account,
          body: push.toJson(_clock()),
        );
        if (answer.status != HttpStatus.ok) throw _problemOf(answer);
        return push.readAnswer(
          answer.json,
          keys: _keys,
          deviceId: account.authorisation.snapshot.deviceId,
        );
      });

  @override
  Future<SyncPage?> pull(
    PhoneAccount account,
    String organisationId, {
    String? after,
  }) => _believed(() async {
    final answer = await _ask(
      'GET',
      SyncPage.path,
      account,
      query: SyncPage.question(organisationId, after: after),
    );
    if (answer.refusal == 'notAllowed') return null;
    if (answer.status != HttpStatus.ok) throw _problemOf(answer);
    return SyncPage.read(
      answer.json,
      keys: _keys,
      deviceId: account.authorisation.snapshot.deviceId,
      organisationId: organisationId,
      after: after,
    );
  });

  Future<ServerAnswer> _ask(
    String method,
    List<String> path,
    PhoneAccount account, {
    Map<String, String>? query,
    Object? body,
  }) async {
    try {
      return await _connection.send(
        method,
        path,
        query: query,
        body: body,
        session: account.session,
      );
    } on NoAnswerException catch (error) {
      throw AccountException(
        AccountProblem.noAnswer,
        mayHaveHappened: error.mayHaveArrived,
      );
    }
  }

  static Future<T> _believed<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FormatException {
      throw const AccountException(
        AccountProblem.notBelieved,
        mayHaveHappened: true,
      );
    }
  }

  static AccountException _problemOf(ServerAnswer answer) =>
      switch (answer.refusal) {
        // The server lost the phone. Signing in registers it again.
        'signInNeeded' ||
        'notRegistered' => const AccountException(AccountProblem.signInNeeded),
        'deviceRevoked' => const AccountException(AccountProblem.deviceRevoked),
        'busy' => AccountException(
          AccountProblem.busy,
          comeAgainAfter: answer.comeAgainAfter,
        ),
        String() => const AccountException(AccountProblem.refused),
        null when answer.status >= 500 => const AccountException(
          AccountProblem.noAnswer,
          mayHaveHappened: true,
        ),
        null => const AccountException(AccountProblem.notBelieved),
      };

  @override
  void close() => _connection.close();
}

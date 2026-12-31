import 'dart:io';

import '../../../core/network/server_connection.dart';
import '../../../core/protocol/message_envelope.dart';
import '../domain/account_server.dart';

class HttpAccountServer implements AccountServer {
  HttpAccountServer(this._connection);

  final ServerConnection _connection;

  @override
  Future<String> signIn({required String email, required String password}) =>
      _begin('sign-in', {'email': email, 'password': password});

  @override
  Future<String> join({
    required String email,
    required String password,
    required String invitation,
  }) => _begin('join', {
    'email': email,
    'password': password,
    'invitation': invitation,
  });

  Future<String> _begin(String step, Map<String, Object?> body) async =>
      switch (await _call('POST', ['account', step], body: body)) {
        {'session': final String session} => session,
        _ => throw const AccountException(AccountProblem.notBelieved),
      };

  @override
  Future<String> challenge(String session) async =>
      switch (await _call('POST', ['devices', 'challenge'], session: session)) {
        {'challenge': final String challenge} => challenge,
        _ => throw const AccountException(AccountProblem.notBelieved),
      };

  @override
  Future<Object?> register(
    String session,
    Map<String, Object?> registration,
    EnvelopeSignature signature,
  ) => _call(
    'POST',
    ['devices', 'register'],
    session: session,
    body: {'registration': registration, 'signature': signature.toJson()},
  );

  @override
  Future<Object?> authorisation(String session) =>
      _call('GET', ['authorisation'], session: session);

  @override
  Future<List<RegisteredPhone>> phones(String session) async {
    final answer = await _call('GET', ['devices'], session: session);
    if (answer case {'devices': final List<Object?> devices}) {
      return [for (final device in devices) ?_phoneIn(device)];
    }
    throw const AccountException(AccountProblem.notBelieved);
  }

  /// Null for a state that this version does not know.
  static RegisteredPhone? _phoneIn(Object? json) {
    if (json case {
      'deviceId': final String deviceId,
      'label': final String label,
      'state': final String state,
      'seenAt': final String seenAt,
      'isThisDevice': final bool isThisDevice,
    }) {
      final known = PhoneState.values.asNameMap()[state];
      final time = DateTime.tryParse(seenAt);
      if (known == null || time == null) return null;
      return RegisteredPhone(
        deviceId: deviceId,
        label: label,
        state: known,
        seenAt: time,
        isThisPhone: isThisDevice,
      );
    }
    return null;
  }

  @override
  Future<void> confirm(String session, String password) => _call(
    'POST',
    ['account', 'confirm'],
    session: session,
    body: {'password': password},
  );

  @override
  Future<void> block(String session, String deviceId, BlockReason reason) =>
      _call(
        'POST',
        ['devices', deviceId, 'revoke'],
        session: session,
        body: {'reason': reason.name},
      );

  @override
  Future<void> signOut(String session) =>
      _call('POST', ['account', 'sign-out'], session: session);

  Future<Object?> _call(
    String method,
    List<String> path, {
    Object? body,
    String? session,
  }) async {
    final ServerAnswer answer;
    try {
      answer = await _connection.send(
        method,
        ['api', 'mobile', ...path],
        body: body,
        session: session,
      );
    } on NoAnswerException catch (error) {
      throw AccountException(
        AccountProblem.noAnswer,
        mayHaveHappened: error.mayHaveArrived,
      );
    }
    final ServerAnswer(:status, :json) = answer;
    if (status == HttpStatus.noContent) return null;
    if (status == HttpStatus.ok && json != null) return json;
    if (status >= 500) {
      throw const AccountException(
        AccountProblem.noAnswer,
        mayHaveHappened: true,
      );
    }
    // Only the server writes this. The page of a Wi-Fi network must not sign
    // anybody out.
    if (json case {'type': 'refusal.v1', 'reason': final String reason}) {
      throw AccountException(
        _reasons[reason] ?? AccountProblem.refused,
        comeAgainAfter: answer.comeAgainAfter,
      );
    }
    throw const AccountException(AccountProblem.notBelieved);
  }

  static final _reasons = {
    for (final problem in const [
      AccountProblem.signInNeeded,
      AccountProblem.wrongCredentials,
      AccountProblem.wrongInvitation,
      AccountProblem.weakPassword,
      AccountProblem.passwordNeeded,
      AccountProblem.deviceRevoked,
      AccountProblem.otherAccount,
      AccountProblem.tooManyDevices,
      AccountProblem.busy,
    ])
      problem.name: problem,
  };

  @override
  void close() => _connection.close();
}

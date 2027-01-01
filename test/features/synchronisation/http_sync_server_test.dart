import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';

import '../../support/account_page.dart';
import '../../support/fake_sync.dart';

/// Over a real connection inside this computer.
void main() {
  late HttpServer http;
  late HttpSyncServer client;
  late AccountOnPhone phone;
  late PhoneAccount account;
  late List<String> requests;

  /// What the server says next.
  late int status;
  late FutureOr<Object?> Function(Map<String, Object?> question) answer;
  late Map<String, String> headers;

  Future<Map<String, Object?>> signed(Map<String, Object?> content) async {
    final full = {
      'deviceId': await phone.id,
      'serverTime': '2026-08-05T09:00:00.000Z',
      ...content,
    };
    return {
      'answer': full,
      'signature': (await phone.server.signer.signatureOf(full)).toJson(),
    };
  }

  setUp(() async {
    requests = [];
    status = 200;
    headers = {};
    phone = AccountOnPhone();
    await phone.signIn();
    account = (await (await phone.keeper()).load())!;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final text = await utf8.decodeStream(request);
      requests.add(
        '${request.method} ${request.uri} '
        '${request.headers.value(HttpHeaders.authorizationHeader)}',
      );
      final response = request.response..statusCode = status;
      headers.forEach(response.headers.set);
      final said = await answer(
        text.isEmpty
            ? request.uri.queryParameters
            : jsonDecode(text) as Map<String, Object?>,
      );
      response.write(said is String ? said : jsonEncode(said));
      await response.close();
    });
    client = HttpSyncServer(
      ServerConnection(Uri.parse('http://127.0.0.1:${http.port}')),
      keys: ServerKeys(await phone.server.id),
      clock: () => DateTime.utc(2026, 8, 5, 9),
    );
  });
  tearDown(() async {
    client.close();
    await http.close(force: true);
  });

  Future<SyncPush> push() async {
    final storage = SyncStockOnPhone(() => phone.now);
    addTearDown(storage.database.close);
    await storage.say();
    return SyncPush('push_1', [
      for (final command in await storage.stock.waiting('acc_abeba'))
        command.message,
    ]);
  }

  test('sends the commands, and believes the signed answer', () async {
    answer = (question) => signed({
      'type': 'sync.push.answer.v1',
      'pushId': question['pushId'],
      'results': [
        for (final command in question['commands']! as List)
          {
            'commandId': (command as Map)['commandId'],
            'outcome': 'accepted',
            'at': '2026-08-05T09:00:00.000Z',
          },
      ],
    });
    final results = await client.push(account, await push());
    expect(results.single, isA<CommandAccepted>());
    expect(requests, ['POST /api/mobile/sync/push Bearer ${account.session}']);
  });

  test('fetches what is new after the bookmark', () async {
    answer = (question) => signed({
      'type': 'sync.pull.answer.v1',
      'organisationId': question['organisation'],
      'after': question['after'],
      'startsAgain': false,
      'changes': [
        {'subject': 'a', 'removed': true},
      ],
      'cursor': 'two',
      'hasMore': false,
    });
    final page = (await client.pull(account, 'org_fire', after: 'one'))!;
    expect((page.cursor, page.changes.single.subject), ('two', 'a'));
    expect(requests.single, contains('organisation=org_fire&after=one'));
  });

  test('says why it did not work', () async {
    for (final (code, body, problem) in [
      (401, 'signInNeeded', AccountProblem.signInNeeded),
      (403, 'notRegistered', AccountProblem.signInNeeded),
      (403, 'deviceRevoked', AccountProblem.deviceRevoked),
      (400, 'notValid', AccountProblem.refused),
      (429, 'busy', AccountProblem.busy),
      (500, null, AccountProblem.noAnswer),
      (302, null, AccountProblem.notBelieved),
      (200, null, AccountProblem.notBelieved),
    ]) {
      status = code;
      headers = {if (code == 429) 'retry-after': '90'};
      answer = (_) => body == null
          ? 'Welcome to our Wi-Fi'
          : {'type': 'refusal.v1', 'reason': body};
      for (final question in [
        () async => client.push(account, await push()),
        () => client.pull(account, 'org_fire'),
      ]) {
        await expectLater(
          question(),
          throwsA(
            isA<AccountException>()
                .having((error) => error.problem, 'problem', problem)
                .having(
                  (error) => error.comeAgainAfter,
                  'pause',
                  code == 429 ? const Duration(seconds: 90) : null,
                ),
          ),
          reason: '$code $body',
        );
      }
    }
  });

  test('an organisation may be none of the business of a person', () async {
    status = 403;
    answer = (_) => {'type': 'refusal.v1', 'reason': 'notAllowed'};
    expect(await client.pull(account, 'org_fire'), isNull);
  });

  test('does not wait for ever for a server that is gone', () async {
    await http.close(force: true);
    await expectLater(
      client.pull(account, 'org_fire'),
      throwsA(
        isA<AccountException>().having(
          (error) => error.problem,
          'problem',
          AccountProblem.noAnswer,
        ),
      ),
    );
  });
}

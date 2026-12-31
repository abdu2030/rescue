import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/account/account.dart';

import '../../support/memory_device_identities.dart';

/// Over a real connection inside this computer.
void main() {
  late HttpServer server;
  late HttpAccountServer client;
  late List<(String, String?, String)> requests;

  /// What the server answers next.
  late int status;
  late Object? body;
  late Map<String, String> headers;

  setUp(() async {
    requests = [];
    status = 200;
    body = null;
    headers = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final text = await utf8.decodeStream(request);
      requests.add((
        '${request.method} ${request.uri.path}',
        request.headers.value(HttpHeaders.authorizationHeader),
        text,
      ));
      final response = request.response..statusCode = status;
      headers.forEach(response.headers.set);
      if (body case final body?) {
        response.write(body is String ? body : jsonEncode(body));
      }
      await response.close();
    });
    client = HttpAccountServer(
      ServerConnection(Uri.parse('http://127.0.0.1:${server.port}')),
    );
  });
  tearDown(() async {
    client.close();
    await server.close(force: true);
  });

  Future<AccountException> problemOf(Future<Object?> work) async {
    try {
      await work;
    } on AccountException catch (error) {
      return error;
    }
    fail('There was no problem.');
  }

  test('asks as the server expects it', () async {
    final signature = await DeviceEnvelopeSigner(
      MemoryDeviceIdentities(),
    ).signatureOf({'type': 'x'});
    body = {'session': 'secret', 'accountId': 'acc_x'};
    expect(await client.signIn(email: 'a@b.org', password: 'p'), 'secret');
    expect(
      await client.join(email: 'a@b.org', password: 'p', invitation: 'CODE'),
      'secret',
    );
    body = {'challenge': 'number'};
    expect(await client.challenge('s'), 'number');
    body = {'snapshot': 1};
    expect(await client.register('s', {'type': 'x'}, signature), body);
    expect(await client.authorisation('s'), body);
    status = 204;
    body = null;
    await client.confirm('s', 'p');
    await client.block('s', 'dev_other', BlockReason.stolen);
    await client.signOut('s');

    expect(requests, [
      (
        'POST /api/mobile/account/sign-in',
        null,
        '{"email":"a@b.org","password":"p"}',
      ),
      (
        'POST /api/mobile/account/join',
        null,
        '{"email":"a@b.org","password":"p","invitation":"CODE"}',
      ),
      ('POST /api/mobile/devices/challenge', 'Bearer s', ''),
      (
        'POST /api/mobile/devices/register',
        'Bearer s',
        jsonEncode({
          'registration': {'type': 'x'},
          'signature': signature.toJson(),
        }),
      ),
      ('GET /api/mobile/authorisation', 'Bearer s', ''),
      ('POST /api/mobile/account/confirm', 'Bearer s', '{"password":"p"}'),
      (
        'POST /api/mobile/devices/dev_other/revoke',
        'Bearer s',
        '{"reason":"stolen"}',
      ),
      ('POST /api/mobile/account/sign-out', 'Bearer s', ''),
    ]);
  });

  test(
    'reads the list of phones, and leaves out what it does not know',
    () async {
      final phone = {
        'deviceId': 'dev_1',
        'label': 'የእኔ ስልክ',
        'platform': 'android',
        'appVersion': '0.1.0',
        'state': 'active',
        'registeredAt': '2026-08-05T09:00:00.000Z',
        'seenAt': '2026-08-05T10:00:00.000Z',
        'isThisDevice': true,
      };
      // A list of bytes, because HttpResponse.write would need another charset.
      headers = {'content-type': 'application/json; charset=utf-8'};
      body = {
        'devices': [
          phone,
          {...phone, 'deviceId': 'dev_2', 'state': 'revoked'},
          {...phone, 'deviceId': 'dev_3', 'state': 'asleep'},
        ],
      };

      final phones = await client.phones('s');

      expect(phones.map((it) => (it.deviceId, it.state)), [
        ('dev_1', PhoneState.active),
        ('dev_2', PhoneState.revoked),
      ]);
      expect(phones.first.label, 'የእኔ ስልክ');
      expect(phones.first.seenAt, DateTime.utc(2026, 8, 5, 10));
      expect(phones.first.isThisPhone, isTrue);
    },
  );

  test('knows why the server did not do it', () async {
    for (final (code, reason, problem) in [
      (401, 'signInNeeded', AccountProblem.signInNeeded),
      (401, 'wrongCredentials', AccountProblem.wrongCredentials),
      (403, 'wrongInvitation', AccountProblem.wrongInvitation),
      (403, 'passwordNeeded', AccountProblem.passwordNeeded),
      (403, 'deviceRevoked', AccountProblem.deviceRevoked),
      (409, 'otherAccount', AccountProblem.otherAccount),
      (409, 'tooManyDevices', AccountProblem.tooManyDevices),
      (422, 'weakPassword', AccountProblem.weakPassword),
      (400, 'notValid', AccountProblem.refused),
      (403, 'aReasonOfTomorrow', AccountProblem.refused),
    ]) {
      status = code;
      body = {'type': 'refusal.v1', 'reason': reason};
      final error = await problemOf(client.authorisation('s'));
      expect(
        (error.problem, error.mayHaveHappened),
        (problem, false),
        reason: reason,
      );
    }
    status = 429;
    headers = {'retry-after': '40'};
    body = {'type': 'refusal.v1', 'reason': 'busy'};
    final busy = await problemOf(client.authorisation('s'));
    expect(busy.problem, AccountProblem.busy);
    expect(busy.comeAgainAfter, const Duration(seconds: 40));
  });

  test('a strange page never signs anybody out or blocks a phone', () async {
    for (final (code, answer) in [
      (200, '<html>Welcome! Please sign in.</html>'),
      (200, ''),
      (302, null),
      (401, '<html>Sign in to our Wi-Fi.</html>'),
      (403, {'statusCode': 403, 'message': 'Forbidden'}),
      (404, null),
    ]) {
      status = code;
      body = answer;
      headers = {'location': '/login'};
      expect(
        (await problemOf(client.authorisation('s'))).problem,
        AccountProblem.notBelieved,
        reason: '$code $answer',
      );
    }
    status = 200;
    body = {'something': 'else'};
    for (final work in [
      () => client.signIn(email: 'a@b.org', password: 'p'),
      () => client.challenge('s'),
      () => client.phones('s'),
    ]) {
      expect((await problemOf(work())).problem, AccountProblem.notBelieved);
    }
  });

  test('a server with a problem may have done it', () async {
    status = 503;
    final broken = await problemOf(client.signOut('s'));
    expect(
      (broken.problem, broken.mayHaveHappened),
      (AccountProblem.noAnswer, true),
    );
    // Without the line that is open already.
    client.close();
    await server.close(force: true);
    final away = await problemOf(client.signOut('s'));
    expect(
      (away.problem, away.mayHaveHappened),
      (AccountProblem.noAnswer, false),
    );
  });
}

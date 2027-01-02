import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/public_records/public_records.dart';

import '../../support/fake_records.dart';

void main() {
  late HttpServer http;
  late HttpRecordServer client;
  late List<HttpRequest> requests;
  late int status;
  late Object? body;

  setUp(() async {
    requests = [];
    status = 200;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      requests.add(request);
      request.response.statusCode = status;
      if (status == 429) request.response.headers.set('retry-after', '60');
      request.response.write(body is String ? body : jsonEncode(body));
      await request.response.close();
    });
    client = HttpRecordServer(
      ServerConnection(Uri.parse('http://127.0.0.1:${http.port}')),
      keys: ServerKeys(await RecordWriter.builtIn.id),
      isExercise: true,
    );
  });
  tearDown(() async {
    client.close();
    await http.close(force: true);
  });

  test('asks without saying who it is', () async {
    body = recordsFixture['answer'];
    final page = await client.pull();
    expect(page.changes, hasLength(10));

    final request = requests.single;
    expect(
      '${request.method} ${request.uri}',
      'GET /api/mobile/reference?type=public.records.pull.v1',
    );
    for (final name in ['authorization', 'user-agent', 'cookie']) {
      expect(request.headers[name], isNull, reason: name);
    }

    body = await RecordWriter.builtIn.answer([], fields: {'after': '5d0c.17'});
    await client.pull(after: '5d0c.17');
    expect(requests.last.uri.queryParameters['after'], '5d0c.17');
  });

  test('believes nothing else', () async {
    Matcher fails(Duration? after) => throwsA(
      isA<NotFetchedException>().having(
        (it) => it.comeAgainAfter,
        'comeAgainAfter',
        after,
      ),
    );
    for (final wrong in <Object?>['<html>', null, recordsFixture]) {
      body = wrong;
      await expectLater(client.pull(), fails(null));
    }
    body = {'type': 'refusal.v1', 'reason': 'busy'};
    status = 429;
    await expectLater(client.pull(), fails(const Duration(minutes: 1)));
    await http.close(force: true);
    await expectLater(client.pull(), fails(null));
  });
}

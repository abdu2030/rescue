import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/protocol/compact_form.dart';
import 'package:rescue/core/protocol/gateway_batch.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/features/server_upload/server_upload.dart';

import '../../support/memory_device_identities.dart';

/// Over a real connection inside this computer.
void main() {
  final signer = DeviceEnvelopeSigner(MemoryDeviceIdentities());
  final example =
      jsonDecode(
            File(
              'docs/protocol/fixtures/gateway-batch.v1.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>;
  final written = (example['request']! as Map)['batch']! as Map;
  final batch = GatewayBatch(written['batchId']! as String, [
    for (final text in written['messages']! as List)
      decodeCompact(base64Url.decode(base64Url.normalize(text as String))),
  ]);

  late HttpServer server;
  late HttpCoordinationServer client;

  /// What the server does with a request.
  late Future<void> Function(HttpRequest request, String body) react;
  late int requests;

  /// Long enough for a busy computer.
  HttpCoordinationServer open({
    Duration timeLimit = const Duration(seconds: 20),
  }) => HttpCoordinationServer(
    ServerConnection(
      Uri.parse('http://127.0.0.1:${server.port}/rescue/'),
      timeLimit: timeLimit,
    ),
    signer: signer,
  );

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    requests = 0;
    server.listen((request) async {
      requests++;
      try {
        await react(request, await utf8.decodeStream(request));
      } on Object {
        // The other side hung up.
      }
    });
    client = open();
  });
  tearDown(() async {
    client.close();
    await server.close(force: true);
  });

  Future<void> answer(
    HttpRequest request, {
    int status = HttpStatus.ok,
    Object? body,
    Map<String, String> headers = const {},
  }) {
    final response = request.response..statusCode = status;
    headers.forEach(response.headers.set);
    response.write(body is String ? body : jsonEncode(body));
    return response.close();
  }

  Future<ServerException> problemOf(
    Future<void> Function(HttpRequest request) reaction,
  ) async {
    react = (request, _) => reaction(request);
    try {
      await client.handOver(batch);
    } on ServerException catch (error) {
      return error;
    }
    fail('There was no problem.');
  }

  test('sends the batch with the signature of this phone', () async {
    late HttpRequest got;
    late Map<String, Object?> body;
    react = (request, text) {
      got = request;
      body = jsonDecode(text) as Map<String, Object?>;
      return answer(request, body: example['answer']);
    };
    final receipts = await client.handOver(batch);
    expect(receipts.map((it) => it != null), [true, true, false]);

    expect(
      (got.method, got.uri.path),
      ('POST', '/rescue/api/mobile/gateway/batch'),
    );
    expect(got.headers.contentType!.mimeType, 'application/json');
    expect(got.headers.value(HttpHeaders.acceptEncodingHeader), 'identity');
    // It says nothing about the phone or the app.
    expect(got.headers.value(HttpHeaders.userAgentHeader), isNull);
    expect(body['batch'], batch.toJson());
    expect(
      body['signature'],
      (await signer.signatureOf(batch.toJson())).toJson(),
    );
  });

  test('knows what each answer means', () async {
    const none = ServerProblem.noAnswer;
    const refused = ServerProblem.refused;
    const strange = ServerProblem.notBelieved;
    for (final (status, problem, mayHaveArrived) in [
      (302, strange, false),
      (400, refused, false),
      (401, refused, false),
      (403, refused, false),
      (404, strange, false),
      (409, refused, false),
      (413, refused, false),
      (429, ServerProblem.busy, false),
      (500, none, true),
      (503, none, true),
    ]) {
      final error = await problemOf(
        (request) => answer(
          request,
          status: status,
          headers: {'location': '/login', 'retry-after': '40'},
        ),
      );
      expect(
        (error.problem, error.mayHaveArrived),
        (problem, mayHaveArrived),
        reason: '$status',
      );
      expect(
        error.comeAgainAfter,
        status == 429 ? const Duration(seconds: 40) : null,
      );
    }
    expect(requests, 10, reason: 'follows nobody to another address');
    final error = await problemOf(
      (request) =>
          answer(request, status: 429, headers: {'retry-after': 'soon'}),
    );
    expect(error.comeAgainAfter, isNull);
  });

  test('does not believe the page of a Wi-Fi network', () async {
    for (final body in [
      '<html>Welcome! Please sign in.</html>',
      '',
      {'batchId': batch.id},
      // A real answer, but one that would fill the memory.
      jsonEncode(example['answer']) + ' ' * 300 * 1024,
    ]) {
      final error = await problemOf((request) => answer(request, body: body));
      expect(error.problem, ServerProblem.notBelieved);
      expect(error.mayHaveArrived, isFalse);
    }
  });

  test('an answer that does not come may have been a yes', () async {
    // The line breaks after the server got everything.
    final broken = await problemOf(
      (request) async =>
          (await request.response.detachSocket(writeHeaders: false)).destroy(),
    );
    expect(
      (broken.problem, broken.mayHaveArrived),
      (ServerProblem.noAnswer, true),
    );
    client.close();
    client = open(timeLimit: const Duration(seconds: 2));
    final late = await problemOf((_) => Completer<void>().future);
    expect((late.problem, late.mayHaveArrived), (ServerProblem.noAnswer, true));

    // And afterwards it works again.
    react = (request, _) => answer(request, body: example['answer']);
    expect(await client.handOver(batch), hasLength(3));
  });

  test('nothing leaves when nobody is there', () async {
    await server.close(force: true);
    final error = await problemOf((_) async {});
    expect(
      (error.problem, error.mayHaveArrived),
      (ServerProblem.noAnswer, false),
    );
  });
}

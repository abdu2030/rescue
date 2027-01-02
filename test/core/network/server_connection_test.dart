import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';

/// Over a real connection inside this computer.
void main() {
  group('the rest of a file', () {
    final file = Uint8List.fromList(List.generate(300000, (i) => i % 251));
    late HttpServer server;
    late ServerConnection connection;
    late void Function(HttpRequest request) answer;
    HttpHeaders? asked;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        asked = request.headers;
        answer(request);
      });
      connection = ServerConnection(
        Uri.parse('http://127.0.0.1:${server.port}'),
        timeLimit: const Duration(milliseconds: 500),
      );
    });
    tearDown(() async {
      connection.close();
      await server.close(force: true);
    });

    /// What arrives, and how it ends.
    Future<(int, Object?)> load({int from = 100000}) async {
      final got = <int>[];
      try {
        await connection
            .restOfFile(['maps', 'a.pmtiles'], from: from, length: file.length)
            .forEach(got.addAll);
      } on Exception catch (error) {
        return (got.length, error);
      }
      expect(got, file.sublist(from));
      return (got.length, null);
    }

    Future<void> expectStop(int after) async {
      final (bytes, error) = await load();
      expect(bytes, after);
      expect(error, isA<NoAnswerException>());
    }

    void give(
      HttpRequest request, {
      int status = HttpStatus.partialContent,
      String range = 'bytes 100000-299999/300000',
      List<int>? body,
    }) {
      request.response
        ..statusCode = status
        ..headers.set(HttpHeaders.contentRangeHeader, range)
        ..add(body ?? file.sublist(100000))
        ..close();
    }

    test('comes from where the phone stopped', () async {
      answer = give;
      expect(await load(), (200000, null));
      expect(asked!.value(HttpHeaders.rangeHeader), 'bytes=100000-');
      expect(asked!.value(HttpHeaders.userAgentHeader), isNull);
      expect(asked!.value(HttpHeaders.acceptEncodingHeader), 'identity');
    });

    for (final (name, status, range) in [
      ('its beginning once more', 200, 'bytes 0-299999/300000'),
      ('another part', 206, 'bytes 0-299999/300000'),
      ('another file', 206, 'bytes 100000-299999/300001'),
      ('another server', 302, 'bytes 100000-299999/300000'),
      ('no file', 404, ''),
    ]) {
      test('is not $name', () async {
        answer = (request) {
          request.response.headers.set(HttpHeaders.retryAfterHeader, '20');
          request.response.headers.set(HttpHeaders.locationHeader, '/b');
          give(request, status: status, range: range);
        };
        final (bytes, error) = await load();
        expect(bytes, 0);
        expect(
          error,
          isA<FileNotGivenException>()
              .having((it) => it.status, 'status', status)
              .having(
                (it) => it.comeAgainAfter,
                'after',
                const Duration(seconds: 20),
              ),
        );
      });
    }

    test('has no more than it said', () async {
      answer = (request) => give(request, body: [...file.sublist(99000)]);
      final (bytes, error) = await load();
      expect(bytes, lessThanOrEqualTo(200000));
      expect(error, isA<NoAnswerException>());
    });

    test('has no end before its end', () async {
      answer = (request) => give(request, body: file.sublist(100000, 150000));
      await expectStop(50000);
    });

    test('does not wait for ever', () async {
      answer = (request) async {
        request.response
          ..statusCode = HttpStatus.partialContent
          ..headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes 100000-299999/300000',
          )
          ..bufferOutput = false
          ..add(file.sublist(100000, 150000));
        await request.response.flush();
      };
      await expectStop(50000);
      answer = (_) {};
      await expectStop(0);
    });

    test('ends when nobody wants it any more', () async {
      answer = (request) => request.response.headers.toString();
      final loading = load();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      connection.close();
      expect((await loading).$2, isA<NoAnswerException>());
    });
  });

  test(
    'asks with the parameters, and without any when there are none',
    () async {
      final asked = <Uri>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        asked.add(request.uri);
        request.response.write('{}');
        await request.response.close();
      });
      final connection = ServerConnection(
        Uri.parse('http://127.0.0.1:${server.port}/centre'),
      );
      addTearDown(() async {
        connection.close();
        await server.close(force: true);
      });

      await connection.send('GET', ['a'], query: {'after': '5d&=c .17'});
      await connection.send('GET', ['a']);

      expect(asked.first.path, '/centre/a');
      expect(asked.first.queryParameters, {'after': '5d&=c .17'});
      expect('${asked.last}', '/centre/a');
    },
  );
}

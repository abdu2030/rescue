import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/network/server_connection.dart';

/// Over a real connection inside this computer.
void main() {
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

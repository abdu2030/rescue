import 'dart:io';

import '../../../core/network/server_connection.dart';
import '../../../core/security/server_keys.dart';
import '../domain/record_server.dart';
import '../domain/records_page.dart';

class HttpRecordServer implements RecordServer {
  const HttpRecordServer(
    this._connection, {
    required ServerKeys keys,
    required this.isExercise,
  }) : _keys = keys;

  final ServerConnection _connection;
  final ServerKeys _keys;
  final bool isExercise;

  @override
  Future<RecordsPage> pull({String? after}) async {
    try {
      final answer = await _connection.send(
        'GET',
        RecordsPage.path,
        query: RecordsPage.question(after: after),
      );
      if (answer.status != HttpStatus.ok) {
        throw NotFetchedException(comeAgainAfter: answer.comeAgainAfter);
      }
      return await RecordsPage.read(
        answer.json,
        keys: _keys,
        isExercise: isExercise,
        after: after,
      );
    } on NoAnswerException {
      throw const NotFetchedException();
    } on FormatException {
      throw const NotFetchedException();
    }
  }

  @override
  void close() => _connection.close();
}

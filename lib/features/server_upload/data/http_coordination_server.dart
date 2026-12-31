import 'dart:io';

import '../../../core/network/server_connection.dart';
import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/gateway_batch.dart';
import '../../../core/security/envelope_signing.dart';
import '../domain/coordination_server.dart';

class HttpCoordinationServer implements CoordinationServer {
  HttpCoordinationServer(
    this._connection, {
    required DeviceEnvelopeSigner signer,
  }) : _signer = signer;

  static const _path = ['api', 'mobile', 'gateway', 'batch'];

  final ServerConnection _connection;
  final DeviceEnvelopeSigner _signer;

  @override
  Future<List<SignedMessage?>> handOver(GatewayBatch batch) async {
    final content = batch.toJson();
    final signature = await _signer.signatureOf(content);
    try {
      final answer = await _connection.send(
        'POST',
        _path,
        body: {'batch': content, 'signature': signature.toJson()},
      );
      if (answer.status != HttpStatus.ok) throw _problemOf(answer);
      return batch.readAnswer(answer.json);
    } on NoAnswerException catch (error) {
      throw ServerException(
        ServerProblem.noAnswer,
        mayHaveArrived: error.mayHaveArrived,
      );
    } on FormatException {
      close();
      throw const ServerException(ServerProblem.notBelieved);
    } on ServerException {
      close();
      rethrow;
    }
  }

  /// The server stores nothing unless it says 200. Only something in front of it
  /// could have lost its answer.
  static ServerException _problemOf(ServerAnswer answer) =>
      switch (answer.status) {
        HttpStatus.tooManyRequests => ServerException(
          ServerProblem.busy,
          comeAgainAfter: answer.comeAgainAfter,
        ),
        HttpStatus.badRequest ||
        HttpStatus.unauthorized ||
        HttpStatus.forbidden ||
        HttpStatus.conflict ||
        HttpStatus.requestEntityTooLarge => const ServerException(
          ServerProblem.refused,
        ),
        >= 500 => const ServerException(
          ServerProblem.noAnswer,
          mayHaveArrived: true,
        ),
        _ => const ServerException(ServerProblem.notBelieved),
      };

  @override
  void close() => _connection.close();
}

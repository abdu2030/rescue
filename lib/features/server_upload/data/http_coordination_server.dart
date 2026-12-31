import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/gateway_batch.dart';
import '../../../core/security/envelope_signing.dart';
import '../domain/coordination_server.dart';

class HttpCoordinationServer implements CoordinationServer {
  HttpCoordinationServer(
    Uri base, {
    required DeviceEnvelopeSigner signer,
    this.timeLimit = const Duration(seconds: 60),
  }) : _signer = signer,
       _address = base.replace(
         pathSegments: [
           ...base.pathSegments.where((segment) => segment.isNotEmpty),
           ...['api', 'mobile', 'gateway', 'batch'],
         ],
       );

  static const _connectLimit = Duration(seconds: 15);

  /// 20 receipts have less than 20 KB.
  static const _mostAnswerBytes = 256 * 1024;

  /// For everything together. A full batch needs 4 kbit/s.
  final Duration timeLimit;
  final Uri _address;
  final DeviceEnvelopeSigner _signer;

  /// Kept, because greeting a server takes long over a bad connection.
  HttpClient? _client;

  @override
  Future<List<SignedMessage?>> handOver(GatewayBatch batch) async {
    final content = batch.toJson();
    final signature = await _signer.signatureOf(content);
    final request = utf8.encode(
      jsonEncode({'batch': content, 'signature': signature.toJson()}),
    );
    var hasLeft = false;
    try {
      final (status, answer) = await _post(
        request,
        onConnected: () => hasLeft = true,
      ).timeout(timeLimit);
      if (status.statusCode != HttpStatus.ok) throw _problemOf(status);
      try {
        return batch.readAnswer(jsonDecode(utf8.decode(answer)));
      } on FormatException {
        throw const ServerException(ServerProblem.notBelieved);
      }
    } on ServerException {
      close();
      rethrow;
    } on Object {
      // Everything from a missing name to a broken line. What was wrong exactly
      // helps nobody, and could name the network.
      close();
      throw ServerException(ServerProblem.noAnswer, mayHaveArrived: hasLeft);
    }
  }

  Future<(HttpClientResponse, Uint8List)> _post(
    List<int> body, {
    required void Function() onConnected,
  }) async {
    final client = _client ??= HttpClient()
      ..connectionTimeout = _connectLimit
      // The server need not know more about the phone.
      ..userAgent = null
      // A small answer could unpack into a huge one.
      ..autoUncompress = false;
    final request = await client.postUrl(_address);
    onConnected();
    request
      ..followRedirects = false
      ..contentLength = body.length
      ..headers.contentType = ContentType.json
      ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity')
      ..add(body);
    final response = await request.close();
    final answer = BytesBuilder(copy: false);
    await for (final part in response) {
      if (answer.length + part.length > _mostAnswerBytes) {
        throw const ServerException(ServerProblem.notBelieved);
      }
      answer.add(part);
    }
    return (response, answer.takeBytes());
  }

  /// The server stores nothing unless it says 200. Only something in front of it
  /// could have lost its answer.
  ServerException _problemOf(HttpClientResponse response) =>
      switch (response.statusCode) {
        HttpStatus.tooManyRequests => ServerException(
          ServerProblem.busy,
          comeAgainAfter: switch (int.tryParse(
            response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
          )) {
            final seconds? when seconds > 0 => Duration(seconds: seconds),
            _ => null,
          },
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
  void close() {
    _client?.close(force: true);
    _client = null;
  }
}

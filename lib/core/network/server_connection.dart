import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What the server said, or something in front of it.
class ServerAnswer {
  const ServerAnswer(this.status, {this.json, this.comeAgainAfter});

  final int status;

  /// Null for everything that is no JSON, such as the page of a Wi-Fi network
  /// that asks for a password.
  final Object? json;

  /// What the server asked for.
  final Duration? comeAgainAfter;

  /// Why the server did not do it. Only the server writes this, so the page of a
  /// Wi-Fi network can neither sign anybody out nor refuse anything.
  String? get refusal => switch (json) {
    {'type': 'refusal.v1', 'reason': final String reason} => reason,
    _ => null,
  };
}

/// Everything from a missing name to a broken line. What was wrong exactly helps
/// nobody, and could name the network.
class NoAnswerException implements Exception {
  const NoAnswerException({required this.mayHaveArrived});

  /// Whether the server may have done it nevertheless.
  final bool mayHaveArrived;

  @override
  String toString() => 'NoAnswerException';
}

/// Speaks JSON with one server, and tells it no more than it has to know.
class ServerConnection {
  ServerConnection(this._base, {this.timeLimit = const Duration(seconds: 60)});

  static const _connectLimit = Duration(seconds: 15);
  static const _mostAnswerBytes = 256 * 1024;

  /// For everything together. A full batch of reports needs 4 kbit/s.
  final Duration timeLimit;
  final Uri _base;

  /// Kept, because greeting a server takes long over a bad connection.
  HttpClient? _client;

  /// Throws a [NoAnswerException] when nobody answered. Follows no redirect, so
  /// that nothing is handed to somebody else.
  Future<ServerAnswer> send(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Object? body,
    String? session,
  }) async {
    final address = _base.replace(
      pathSegments: [
        ..._base.pathSegments.where((segment) => segment.isNotEmpty),
        ...path,
      ],
      queryParameters: query,
    );
    var hasLeft = false;
    try {
      return await _exchange(
        method,
        address,
        body == null ? null : utf8.encode(jsonEncode(body)),
        session: session,
        onConnected: () => hasLeft = true,
      ).timeout(timeLimit);
    } on Object {
      close();
      throw NoAnswerException(mayHaveArrived: hasLeft);
    }
  }

  Future<ServerAnswer> _exchange(
    String method,
    Uri address,
    List<int>? body, {
    required String? session,
    required void Function() onConnected,
  }) async {
    final client = _client ??= HttpClient()
      ..connectionTimeout = _connectLimit
      // The server need not know more about the phone.
      ..userAgent = null
      // A small answer could unpack into a huge one.
      ..autoUncompress = false;
    final request = await client.openUrl(method, address);
    onConnected();
    request
      ..followRedirects = false
      ..contentLength = body?.length ?? 0
      ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    if (session != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $session');
    }
    if (body != null) {
      request
        ..headers.contentType = ContentType.json
        ..add(body);
    }
    final response = await request.close();
    return ServerAnswer(
      response.statusCode,
      json: _read(await _bytesOf(response)),
      comeAgainAfter: switch (int.tryParse(
        response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
      )) {
        final seconds? when seconds > 0 => Duration(seconds: seconds),
        _ => null,
      },
    );
  }

  /// Null when there are more than the server ever sends.
  Future<Uint8List?> _bytesOf(HttpClientResponse response) async {
    final answer = BytesBuilder(copy: false);
    await for (final part in response) {
      if (answer.length + part.length > _mostAnswerBytes) {
        // The rest is not worth waiting for.
        close();
        return null;
      }
      answer.add(part);
    }
    return answer.takeBytes();
  }

  static Object? _read(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(bytes));
    } on FormatException {
      return null;
    }
  }

  void close() {
    _client?.close(force: true);
    _client = null;
  }
}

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

/// Something else came than the rest of the file.
class FileNotGivenException implements Exception {
  const FileNotGivenException(this.status, {this.comeAgainAfter});

  final int status;

  /// What the server asked for.
  final Duration? comeAgainAfter;

  @override
  String toString() => 'FileNotGivenException';
}

/// Speaks with one server, and tells it no more than it has to know.
class ServerConnection {
  ServerConnection(this._base, {this.timeLimit = const Duration(seconds: 60)});

  static const _connectLimit = Duration(seconds: 15);
  static const _mostAnswerBytes = 256 * 1024;

  /// For everything together. A full batch of reports needs 4 kbit/s. For a file it
  /// is how long nothing may come.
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
    final address = _addressOf(path, query: query);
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

  /// What is missing of a file with [length] bytes that everybody may have. Begins
  /// at the byte [from].
  ///
  /// Ends without an error only when all of it came. Otherwise it throws a
  /// [NoAnswerException], or a [FileNotGivenException] before the first byte.
  Stream<List<int>> restOfFile(
    List<String> path, {
    required int from,
    required int length,
  }) async* {
    final HttpClientResponse response;
    try {
      final request = await _open('GET', _addressOf(path)).timeout(timeLimit);
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
      response = await request.close().timeout(timeLimit);
    } on Object {
      close();
      throw const NoAnswerException(mayHaveArrived: true);
    }
    // The page of a Wi-Fi network is never taken for a part of the file, and
    // neither is its beginning once more.
    if (response.statusCode != HttpStatus.partialContent ||
        response.headers.value(HttpHeaders.contentRangeHeader) !=
            'bytes $from-${length - 1}/$length') {
      close();
      throw FileNotGivenException(
        response.statusCode,
        comeAgainAfter: _comeAgainAfter(response),
      );
    }
    var at = from;
    try {
      await for (final part in response.timeout(timeLimit)) {
        at += part.length;
        if (at > length) break;
        yield part;
      }
    } on Object {
      at = -1;
    }
    if (at == length) return;
    close();
    throw const NoAnswerException(mayHaveArrived: true);
  }

  Uri _addressOf(List<String> path, {Map<String, String>? query}) =>
      _base.replace(
        pathSegments: [
          ..._base.pathSegments.where((segment) => segment.isNotEmpty),
          ...path,
        ],
        queryParameters: query,
      );

  Future<HttpClientRequest> _open(String method, Uri address) async {
    final client = _client ??= HttpClient()
      ..connectionTimeout = _connectLimit
      // The server need not know more about the phone.
      ..userAgent = null
      // A small answer could unpack into a huge one.
      ..autoUncompress = false;
    final request = await client.openUrl(method, address);
    return request
      ..followRedirects = false
      ..headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
  }

  Future<ServerAnswer> _exchange(
    String method,
    Uri address,
    List<int>? body, {
    required String? session,
    required void Function() onConnected,
  }) async {
    final request = await _open(method, address);
    onConnected();
    request.contentLength = body?.length ?? 0;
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
      comeAgainAfter: _comeAgainAfter(response),
    );
  }

  static Duration? _comeAgainAfter(HttpClientResponse response) =>
      switch (int.tryParse(
        response.headers.value(HttpHeaders.retryAfterHeader) ?? '',
      )) {
        final seconds? when seconds > 0 => Duration(seconds: seconds),
        _ => null,
      };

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

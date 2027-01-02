import 'dart:async';
import 'dart:io';

import 'real_server.dart';

/// How a question to the server can end.
enum LineFault {
  none,

  /// The line breaks before the server gets anything.
  cutBefore,

  /// The server did it, and nobody hears that.
  cutAfter,

  /// Half of the answer arrives.
  cutInside,

  /// Something on the way sends the question twice.
  twice,

  /// A Wi-Fi network that wants a password first.
  signInPage,

  /// Something in front of the server says that it is down.
  noServer,

  /// The server is killed while it works.
  serverDies,
}

/// What lies between a phone and the real server.
class BadLine {
  BadLine._(this._line, this._server);

  static Future<BadLine> to(RealServer server) async {
    final it = BadLine._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      server,
    );
    it._line.listen((question) => unawaited(it._pass(question)));
    return it;
  }

  final HttpServer _line;
  final RealServer _server;
  final _client = HttpClient()
    ..autoUncompress = false
    ..userAgent = null;

  Uri get address => Uri.parse('http://127.0.0.1:${_line.port}');

  /// What happens to the next question. [path] tells what it is about.
  LineFault Function(String path) faultOf = (_) => LineFault.none;

  /// How often each thing happened.
  final happened = <LineFault, int>{};

  Future<void> close() async {
    _client.close(force: true);
    await _line.close(force: true);
  }

  Future<void> _pass(HttpRequest question) async {
    final body = await question.expand((part) => part).toList();
    final fault = faultOf(question.uri.path);
    happened.update(fault, (count) => count + 1, ifAbsent: () => 1);
    final answer = question.response;
    switch (fault) {
      case LineFault.cutBefore:
        return _cut(answer);
      case LineFault.signInPage:
        answer.headers.contentType = ContentType.html;
        answer.write('<html><body>Welcome! Password?</body></html>');
        await answer.close();
      case LineFault.noServer:
        answer.statusCode = HttpStatus.badGateway;
        answer.write('502 Bad Gateway');
        await answer.close();
      case LineFault.twice:
        await _ask(question, body);
        await _handOn(answer, await _ask(question, body));
      case LineFault.serverDies:
        final asked = _ask(question, body);
        await _server.kill();
        // It may have been faster.
        await _handOn(answer, await asked);
      case LineFault.cutAfter:
        await _ask(question, body);
        return _cut(answer);
      case LineFault.cutInside:
        final said = await _ask(question, body);
        if (said == null) return _cut(answer);
        final socket = await answer.detachSocket(writeHeaders: false);
        socket
          ..write('HTTP/1.1 ${said.status} OK\r\n')
          ..write('Content-Type: application/json\r\n')
          ..write(switch (said.range) {
            null => '',
            final range => 'Content-Range: $range\r\n',
          })
          ..write('Content-Length: ${said.body.length}\r\n\r\n')
          ..add(said.body.sublist(0, said.body.length ~/ 2));
        await socket.flush();
        socket.destroy();
      case LineFault.none:
        await _handOn(answer, await _ask(question, body));
    }
  }

  static Future<void> _cut(HttpResponse answer) async =>
      (await answer.detachSocket(writeHeaders: false)).destroy();

  /// Null when the server did not answer.
  Future<_Said?> _ask(HttpRequest question, List<int> body) async {
    // Windows needs two seconds to find that out.
    if (!_server.isRunning) return null;
    try {
      final target = _server.address.replace(
        path: question.uri.path,
        query: question.uri.hasQuery ? question.uri.query : null,
      );
      final request = await _client.openUrl(question.method, target);
      request.followRedirects = false;
      for (final name in _passedOn) {
        final value = question.headers.value(name);
        if (value != null) request.headers.set(name, value);
      }
      request
        ..contentLength = body.length
        ..add(body);
      final response = await request.close();
      return (
        status: response.statusCode,
        retryAfter: response.headers.value(HttpHeaders.retryAfterHeader),
        range: response.headers.value(HttpHeaders.contentRangeHeader),
        body: await response.expand((part) => part).toList(),
      );
    } on IOException {
      return null;
    }
  }

  static const _passedOn = [
    HttpHeaders.authorizationHeader,
    HttpHeaders.contentTypeHeader,
    HttpHeaders.rangeHeader,
  ];

  static Future<void> _handOn(HttpResponse answer, _Said? said) async {
    if (said == null) return _cut(answer);
    answer.statusCode = said.status;
    if (said.status != HttpStatus.noContent) {
      answer.headers.contentType = ContentType.json;
    }
    if (said.retryAfter case final after?) {
      answer.headers.set(HttpHeaders.retryAfterHeader, after);
    }
    if (said.range case final range?) {
      answer.headers.set(HttpHeaders.contentRangeHeader, range);
    }
    answer.add(said.body);
    await answer.close();
  }
}

typedef _Said = ({
  int status,
  String? retryAfter,
  String? range,
  List<int> body,
});

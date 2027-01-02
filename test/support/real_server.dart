import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:rescue/core/security/device_identity.dart';

/// The server of `backend/`, which the test starts by itself. It has a key, data,
/// and a place of its own, and nothing stays of it.
class RealServer {
  RealServer._(this._folder, this._port, this.id);

  /// Where the built server is, such as `backend/dist`. See "App and Server
  /// Together" in `docs/environments.md`.
  static const _built = String.fromEnvironment('RESCUEMESH_TEST_BACKEND');
  static const Object skip = _built == '' ? 'needs the built server' : false;

  static Future<RealServer> start() async {
    final folder = Directory.systemTemp.createTempSync('rescue_server_');
    final free = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = free.port;
    await free.close();
    final publicKey = await _node([
      '-e',
      '''
        const { generateKeyPairSync } = require("node:crypto");
        const { privateKey, publicKey } = generateKeyPairSync("ed25519");
        const secret = privateKey.export({ type: "pkcs8", format: "pem" });
        require("node:fs").writeFileSync(process.argv[1], secret);
        process.stdout.write(publicKey.export({ format: "jwk" }).x);
      ''',
      _keyIn(folder),
    ]);
    final server = RealServer._(
      folder,
      port,
      DeviceIdentity.fromPublicKey(
        base64Url.decode(base64Url.normalize(publicKey)),
        createdAt: DateTime.utc(2026),
      ).deviceId,
    );
    await server.startAgain();
    return server;
  }

  final Directory _folder;
  final int _port;

  /// With this the phones know its answers.
  final String id;
  Process? _process;
  bool get isRunning => _process != null;

  Uri get address => Uri.parse('http://127.0.0.1:$_port');

  static String _keyIn(Directory folder) => p.join(folder.path, 'server.key');

  Map<String, String> get _environment => {
    'RESCUEMESH_ENV': 'development',
    'PORT': '$_port',
    'RESCUEMESH_DATA_DIR': p.join(_folder.path, 'data'),
    'RESCUEMESH_SERVER_KEY_FILE': _keyIn(_folder),
  };

  static Future<String> _node(
    List<String> arguments, {
    Map<String, String>? environment,
  }) async {
    final ended = await Process.run(
      'node',
      arguments,
      environment: environment,
    );
    if (ended.exitCode != 0) throw StateError('${ended.stderr}');
    return '${ended.stdout}';
  }

  Future<String> _command(String name, List<String> arguments) =>
      _node([p.join(_built, name), ...arguments], environment: _environment);

  /// Returns the code with which its first administrator signs in.
  Future<String> addOrganisation(String email) async {
    final told = await _command('new-organisation.js', ['Test centre', email]);
    return RegExp('Code for .*: (.*)').firstMatch(told)![1]!.trim();
  }

  /// Everybody gets it, as `npm run record` publishes it.
  Future<void> publish(Map<String, Object?> record) async {
    final file = File(p.join(_folder.path, 'record.json'));
    await file.writeAsString(jsonEncode(record));
    await _command('publish-record.js', [file.path]);
  }

  Future<void> withdraw(String subject) =>
      _command('publish-record.js', ['--remove', subject]);

  /// Puts a file where the phones can load it, as soon as it is published.
  Future<void> putDownload(String path, List<int> bytes) async {
    final file = File(p.join(_folder.path, 'data', 'downloads', path));
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  /// With the data that it had.
  Future<void> startAgain() async {
    final process = await Process.start('node', [
      '-e',
      // It ends with the test, also when somebody cuts that off.
      '''
        process.stdin.on("end", () => process.exit()).resume();
        require(require("node:path").resolve(process.argv[1]));
      ''',
      p.join(_built, 'main.js'),
    ], environment: _environment);
    unawaited(process.stdout.drain<void>());
    final errors = process.stderr.transform(utf8.decoder).join();
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(seconds: 30)) {
      try {
        final socket = await Socket.connect('127.0.0.1', _port);
        socket.destroy();
        _process = process;
        return;
      } on SocketException {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    process.kill(ProcessSignal.sigkill);
    throw StateError('The server does not start: ${await errors}');
  }

  /// As when the power fails. It can finish nothing.
  Future<void> kill() async {
    final process = _process;
    _process = null;
    if (process == null) return;
    process.kill(ProcessSignal.sigkill);
    await process.exitCode;
  }

  /// What [query] finds in `accounts.sqlite` while the server does not run.
  Future<List<Map<String, Object?>>> read(String query) async => [
    for (final row
        in jsonDecode(
              await _node([
                '-e',
                '''
                  const { DatabaseSync } = require("node:sqlite");
                  const file = new DatabaseSync(process.argv[1]);
                  const rows = file.prepare(process.argv[2]).all();
                  process.stdout.write(JSON.stringify(rows));
                ''',
                p.join(_folder.path, 'data', 'accounts.sqlite'),
                query,
              ]),
            )
            as List)
      row as Map<String, Object?>,
  ];

  Future<void> remove() async {
    await kill();
    await _folder.delete(recursive: true);
  }
}

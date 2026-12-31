import '../../../core/protocol/compact_form.dart';
import '../../../core/protocol/gateway_batch.dart';

/// The way to the coordination centre over the internet.
abstract interface class CoordinationServer {
  /// The receipt for each message, or null for one that the server refused. The
  /// receipts still have to be checked.
  ///
  /// Throws a [ServerException] when the server took none of them, or did not
  /// say so.
  Future<List<SignedMessage?>> handOver(GatewayBatch batch);

  void close();
}

enum ServerProblem {
  noAnswer,

  /// Something else answered, such as the page of a Wi-Fi network that asks for
  /// a password, or a server that is not that of the coordination centre.
  notBelieved,

  /// The server does not want anything of this phone.
  refused,

  /// This phone has handed over so much that it has to wait.
  busy,
}

class ServerException implements Exception {
  const ServerException(
    this.problem, {
    this.mayHaveArrived = false,
    this.comeAgainAfter,
  });

  final ServerProblem problem;

  /// Whether the server may have the messages nevertheless.
  final bool mayHaveArrived;

  /// What the server asked for.
  final Duration? comeAgainAfter;

  @override
  String toString() => 'ServerException: ${problem.name}';
}

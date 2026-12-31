import '../../../server_upload/domain/coordination_server.dart';

/// How the way over the internet is doing.
typedef ServerStatus = ({
  /// Null when the server has not answered since the app was opened.
  DateTime? answeredAt,

  /// Null when the last try worked, and before the first one.
  ServerProblem? problem,

  /// While this phone leaves the server alone.
  DateTime? nextTryAt,
});

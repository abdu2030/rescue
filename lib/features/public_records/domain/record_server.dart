import 'records_page.dart';

/// There is nothing that this phone can believe now. Why does not matter here,
/// because nobody can do anything about it.
class NotFetchedException implements Exception {
  const NotFetchedException({this.comeAgainAfter});

  /// What the server asked for.
  final Duration? comeAgainAfter;
}

/// Tells everybody the same, without asking who they are.
abstract interface class RecordServer {
  /// Throws a [NotFetchedException].
  Future<RecordsPage> pull({String? after});

  void close();
}

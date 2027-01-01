import '../../account/domain/account_keeper.dart';
import 'sync_page.dart';
import 'sync_push.dart';

/// The way to the organisations over the internet. See
/// `docs/protocol/synchronisation-v1.md`.
///
/// Every method throws an `AccountException` when the server did not do it. Then
/// nobody knows what became of the commands.
abstract interface class SyncServer {
  /// One result for each command, in the same order.
  Future<List<CommandResult>> push(PhoneAccount account, SyncPush push);

  /// Null when the person has nothing to do with this organisation any more.
  Future<SyncPage?> pull(
    PhoneAccount account,
    String organisationId, {
    String? after,
  });

  /// Ends also what is under way.
  void close();
}

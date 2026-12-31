import '../../../core/protocol/message_envelope.dart';

/// Everything about accounts and registered phones that needs the server. See
/// `docs/protocol/accounts-and-devices-v1.md`.
///
/// Every method throws an [AccountException] when the server did not do it.
abstract interface class AccountServer {
  /// The secret of a new session.
  Future<String> signIn({required String email, required String password});

  /// The same with the first use of an invitation. It makes an account when
  /// there is none with this address.
  Future<String> join({
    required String email,
    required String password,
    required String invitation,
  });

  /// A number that this phone has to sign, to prove its key.
  Future<String> challenge(String session);

  /// What the server allows this phone without internet. The signature still has
  /// to be checked, here and in [authorisation].
  Future<Object?> register(
    String session,
    Map<String, Object?> registration,
    EnvelopeSignature signature,
  );

  Future<Object?> authorisation(String session);

  Future<List<RegisteredPhone>> phones(String session);

  /// Says that the person typed the password a moment ago.
  Future<void> confirm(String session, String password);

  /// For good. The key of that phone never counts again.
  Future<void> block(String session, String deviceId, BlockReason reason);

  Future<void> signOut(String session);

  void close();
}

enum AccountProblem {
  noAnswer,

  /// Something else answered, such as the page of a Wi-Fi network that asks for
  /// a password, or a server that is not that of the coordination centre.
  notBelieved,

  /// Also for every reason that this version does not know.
  refused,
  signInNeeded,
  wrongCredentials,
  wrongInvitation,
  weakPassword,
  passwordNeeded,
  deviceRevoked,

  /// Somebody else did not sign out on this phone.
  otherAccount,
  tooManyDevices,
  busy,
}

class AccountException implements Exception {
  const AccountException(
    this.problem, {
    this.mayHaveHappened = false,
    this.hasAccount = false,
    this.comeAgainAfter,
  });

  final AccountProblem problem;

  /// Whether the server may have done it nevertheless.
  final bool mayHaveHappened;

  /// The invitation was used and the account is there. Only the phone could not
  /// be registered, so signing in is enough the next time.
  final bool hasAccount;

  /// What the server asked for.
  final Duration? comeAgainAfter;

  @override
  String toString() => 'AccountException: ${problem.name}';
}

/// Why a phone must not be trusted any more.
enum BlockReason { lost, stolen, replaced }

enum PhoneState { active, signedOut, revoked }

/// A phone of this account, as the server knows it.
class RegisteredPhone {
  const RegisteredPhone({
    required this.deviceId,
    required this.label,
    required this.state,
    required this.seenAt,
    required this.isThisPhone,
  });

  final String deviceId;

  /// The person chose it.
  final String label;
  final PhoneState state;

  /// When it spoke with the server last.
  final DateTime seenAt;
  final bool isThisPhone;
}

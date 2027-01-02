import '../../../core/protocol/phone_capabilities.dart';
import '../../../core/security/device_identity.dart';
import '../../../core/security/envelope_signing.dart';
import '../../../core/security/offline_authorisation.dart';
import '../../../core/security/server_keys.dart';
import 'account_server.dart';

/// Who is signed in on this phone.
class PhoneAccount {
  const PhoneAccount({
    required this.session,
    required this.email,
    required this.label,
    required this.authorisation,
    this.hasEnded = false,
  });

  /// Whoever has this secret speaks for the person. It never leaves the phone
  /// except to the server.
  final String session;
  final String email;

  /// How the person calls this phone.
  final String label;
  final OfflineAuthorisation authorisation;

  /// The server wants the password again. Until then, [authorisation] goes on as
  /// without internet.
  final bool hasEnded;

  PhoneAccount copyWith({
    OfflineAuthorisation? authorisation,
    bool? hasEnded,
  }) => PhoneAccount(
    session: session,
    email: email,
    label: label,
    authorisation: authorisation ?? this.authorisation,
    hasEnded: hasEnded ?? this.hasEnded,
  );
}

/// Keeps the account in the secure storage of this phone.
abstract interface class AccountStore {
  /// Null when nobody is signed in, or when it cannot be read.
  Future<PhoneAccount?> read();

  Future<void> write(PhoneAccount account);

  Future<void> delete();

  /// Whether this phone was blocked since somebody signed in last.
  Future<bool> wasBlocked();

  Future<void> noteBlocked({required bool wasBlocked});
}

/// What this phone tells the server about itself.
typedef PhoneDescription = ({
  String platform,
  String appVersion,
  PhoneCapabilities capabilities,
});

/// Signs in and out, and renews what this phone may do without internet.
class AccountKeeper {
  AccountKeeper({
    required AccountServer server,
    required AccountStore store,
    required DeviceIdentityRepository identities,
    required Future<PhoneDescription> Function() describe,
    required ServerKeys keys,
    required bool isExercise,
    DateTime Function()? clock,
  }) : _server = server,
       _store = store,
       _identities = identities,
       _describe = describe,
       _keys = keys,
       _isExercise = isExercise,
       _clock = clock ?? DateTime.now;

  final AccountServer _server;
  final AccountStore _store;
  final DeviceIdentityRepository _identities;
  final Future<PhoneDescription> Function() _describe;
  final ServerKeys _keys;
  final bool _isExercise;
  final DateTime Function() _clock;

  /// An invitation whose answer was lost. It may have been used.
  (String, String)? _unanswered;

  Future<void> _last = Future.value();

  /// So that a renewal never brings back an account that was signed out.
  Future<T> _oneAtATime<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> wasBlocked() => _store.wasBlocked();

  Future<PhoneAccount?> load() => _oneAtATime(() async {
    final account = await _store.read();
    if (account == null) return null;
    final now = _clock();
    final known = account.authorisation;
    final seen = known.seenOn(now);
    // To the hour is enough, and saves the storage.
    if (seen.seenAt.difference(known.seenAt) < const Duration(hours: 1)) {
      return account;
    }
    final newer = account.copyWith(authorisation: seen);
    await _store.write(newer);
    return newer;
  });

  /// With an [invitation] only the first time, or for another organisation.
  Future<PhoneAccount> signIn({
    required String email,
    required String password,
    required String label,
    String? invitation,
  }) => _oneAtATime(() async {
    final session = invitation == null
        ? await _server.signIn(email: email, password: password)
        : await _join(email, password, invitation);
    try {
      final account = PhoneAccount(
        session: session,
        email: email,
        label: label,
        authorisation: await _register(session, label),
      );
      await _store.write(account);
      await _store.noteBlocked(wasBlocked: false);
      return account;
    } on AccountException catch (error) {
      if (invitation == null) rethrow;
      throw AccountException(
        error.problem,
        hasAccount: true,
        comeAgainAfter: error.comeAgainAfter,
      );
    }
  });

  /// When the answer of the first try was lost, the invitation may be used and
  /// the account there. Then signing in does the rest.
  Future<String> _join(String email, String password, String code) async {
    final wasLost = _unanswered == (email, code);
    try {
      final session = await _server.join(
        email: email,
        password: password,
        invitation: code,
      );
      _unanswered = null;
      return session;
    } on AccountException catch (error) {
      if (error.mayHaveHappened) _unanswered = (email, code);
      if (!wasLost || error.problem != AccountProblem.wrongInvitation) rethrow;
      return _server.signIn(email: email, password: password);
    }
  }

  Future<OfflineAuthorisation> _register(String session, String label) async {
    try {
      return await _prove(session, label);
    } on AccountException catch (error) {
      const taken = {AccountProblem.deviceRevoked, AccountProblem.otherAccount};
      if (!taken.contains(error.problem)) rethrow;
      // The old key belongs to somebody else, who could not sign out here, or it
      // was blocked. It stays on their list, and this is a new phone.
      await _identities.rotateDeviceKey(_clock());
      return _prove(session, label);
    }
  }

  Future<OfflineAuthorisation> _prove(String session, String label) async {
    final (:platform, :appVersion, :capabilities) = await _describe();
    final registration = {
      'type': 'device.registration.v1',
      'challenge': await _server.challenge(session),
      'label': label,
      'platform': platform,
      'appVersion': appVersion,
      'capabilities': capabilities.toJson(),
    };
    final signature = await DeviceEnvelopeSigner(
      _identities,
    ).signatureOf(registration);
    return _check(await _server.register(session, registration, signature));
  }

  Future<OfflineAuthorisation> _check(Object? json) async {
    final identity = await _identities.loadOrCreate();
    try {
      final now = _clock();
      return OfflineAuthorisation(
        await OfflineAuthorisationSnapshot.read(
          json,
          keys: _keys,
          deviceId: identity.deviceId,
          isExercise: _isExercise,
        ),
        receivedAt: now,
        seenAt: now,
      );
    } on FormatException {
      throw const AccountException(AccountProblem.notBelieved);
    }
  }

  /// Asks what this phone may do now, unless it asked less than [olderThan] ago.
  /// Null when nobody is signed in any more.
  Future<PhoneAccount?> renew({Duration? olderThan}) => _oneAtATime(
    () => _asSignedIn((account) async {
      if (olderThan != null) {
        final now = _clock();
        final known = account.authorisation;
        final age = now.difference(known.receivedAt);
        // It also ends when the clock was ahead and is right again.
        final isOver =
            known.statusAt(now) == OfflineAuthorisationStatus.expired;
        if (!isOver && !age.isNegative && age < olderThan) return account;
      }
      final renewed = account.copyWith(
        authorisation: await _check(
          await _server.authorisation(account.session),
        ),
        hasEnded: false,
      );
      await _store.write(renewed);
      return renewed;
    }),
  );

  Future<List<RegisteredPhone>> phones() => _oneAtATime(
    () async =>
        await _asSignedIn((account) => _server.phones(account.session)) ??
        (throw const AccountException(AccountProblem.signInNeeded)),
  );

  /// Needs a [password] when the person typed it more than ten minutes ago.
  Future<void> block(
    RegisteredPhone phone,
    BlockReason reason, {
    String? password,
  }) => _oneAtATime(
    () => _asSignedIn((account) async {
      if (password != null) await _server.confirm(account.session, password);
      await _server.block(account.session, phone.deviceId, reason);
    }),
  );

  /// Removes the account from this phone in any case. False when the server
  /// could not be told, so that the phone stays on the list.
  Future<bool> signOut() => _oneAtATime(() async {
    final account = await _store.read();
    if (account == null) return true;
    await _store.delete();
    try {
      await _server.signOut(account.session);
      return true;
    } on AccountException catch (error) {
      switch (error.problem) {
        case AccountProblem.signInNeeded:
          return true;
        case AccountProblem.deviceRevoked:
          await _store.noteBlocked(wasBlocked: true);
          return true;
        default:
          return false;
      }
    }
  });

  /// Something else that only the account of this phone may do. It can take long,
  /// so it does not hold up signing out. Null when nobody is signed in any more.
  Future<T?> ask<T>(Future<T> Function(PhoneAccount account) action) async {
    final account = await _oneAtATime(_store.read);
    if (account == null) return null;
    try {
      return await action(account);
    } on AccountException catch (error) {
      await _oneAtATime(() => _learnFrom(error, account));
      rethrow;
    }
  }

  Future<T?> _asSignedIn<T>(Future<T> Function(PhoneAccount) action) async {
    final account = await _store.read();
    if (account == null) return null;
    try {
      return await action(account);
    } on AccountException catch (error) {
      await _learnFrom(error, account);
      rethrow;
    }
  }

  /// Every answer may say that this phone does not belong to the account any
  /// more.
  Future<void> _learnFrom(AccountException error, PhoneAccount asked) async {
    final account = await _store.read();
    // Somebody else may have signed in since the question.
    if (account == null || account.session != asked.session) return;
    switch (error.problem) {
      case AccountProblem.deviceRevoked:
        await _forgetBlocked();
      case AccountProblem.signInNeeded:
        await _store.write(account.copyWith(hasEnded: true));
      default:
    }
  }

  /// The phone of a guest from now on. It keeps its key, so that an SOS that is on
  /// its way can still be ended.
  Future<void> _forgetBlocked() async {
    // The account goes last. If the app ends before, the server says it again.
    await _store.noteBlocked(wasBlocked: true);
    await _store.delete();
  }

  void close() => _server.close();
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/security/app_lock.dart';
import '../../../../core/security/offline_authorisation.dart';
import '../../domain/account_keeper.dart';
import '../../domain/account_server.dart';

/// What the page shows about the account of this phone.
class AccountController extends ChangeNotifier {
  AccountController({
    required AccountKeeper keeper,
    required AppLockController lock,
    DateTime Function()? clock,
  }) : _keeper = keeper,
       _lock = lock,
       _clock = clock ?? DateTime.now;

  /// The server blocks a phone at once. This is only how fast the phone itself
  /// learns it, and a new role.
  static const _renewEvery = Duration(hours: 1);

  final AccountKeeper _keeper;
  final AppLockController _lock;
  final DateTime Function() _clock;

  bool _isDisposed = false;
  DateTime? _askedAt;

  bool isLoading = true;

  /// The server is asked for something that the person waits for.
  bool isBusy = false;

  /// Null when nobody is signed in.
  PhoneAccount? account;
  bool wasBlocked = false;

  /// What went wrong with the last thing that the person wanted.
  AccountException? problem;

  /// Why the page is still locked after the person tried to open it.
  UnlockResult? lockProblem;

  /// Null until the server said which ones there are.
  List<RegisteredPhone>? phones;
  AccountException? phonesProblem;

  /// The last phone that was blocked here.
  RegisteredPhone? blocked;

  /// The person signed out, but the server does not know it.
  bool isSignedOutAlone = false;

  DateTime get now => _clock();

  bool get isLocked => !_lock.isUnlocked;

  OfflineAuthorisationStatus? get status =>
      account?.authorisation.statusAt(now);

  Future<void> load() async {
    await _read();
    isLoading = false;
    _changed();
    await _renewWhenOld();
  }

  /// Something else asked the server, and may have learned that this phone does
  /// not belong to the account any more.
  Future<void> reread() async {
    if (isLoading || isBusy) return;
    await _read();
    _changed();
  }

  Future<void> _read() async {
    try {
      account = await _keeper.load();
      wasBlocked = await _keeper.wasBlocked();
    } on Object {
      // Without its secure storage the phone knows no account. An SOS works.
      account = null;
    }
  }

  void hideApp() => _lock.hideApp();

  void showApp() {
    _lock.showApp();
    if (isLoading) return;
    _changed();
    unawaited(_renewWhenOld());
  }

  /// Without a word when it does not work, because nobody asked for it.
  Future<void> _renewWhenOld() async {
    final account = this.account;
    if (account == null || account.hasEnded) return;
    final last = _askedAt ?? account.authorisation.receivedAt;
    final age = now.difference(last);
    // It also ends when the clock was ahead and is right again.
    final isOver = status == OfflineAuthorisationStatus.expired;
    if (!isOver && !age.isNegative && age < _renewEvery) return;
    _askedAt = now;
    try {
      this.account = await _keeper.renew(olderThan: _renewEvery);
    } on AccountException {
      await _read();
    }
    _changed();
  }

  Future<void> signIn({
    required String email,
    required String password,
    required String label,
    String? invitation,
  }) => _wait(() async {
    account = await _keeper.signIn(
      email: email,
      password: password,
      label: label,
      invitation: invitation,
    );
    wasBlocked = false;
    isSignedOutAlone = false;
    // Whoever knows the password may see what is behind it.
    _lock.open();
    lockProblem = null;
    await _loadPhones();
  });

  Future<void> unlock({required String reason}) async {
    final result = await _lock.unlock(reason: reason);
    lockProblem = result == UnlockResult.unlocked ? null : result;
    _changed();
    if (!isLocked) await loadPhones();
  }

  Future<void> loadPhones() async {
    if (account == null || account!.hasEnded) return;
    await _loadPhones();
    _changed();
  }

  Future<void> _loadPhones() async {
    try {
      phones = await _keeper.phones();
      phonesProblem = null;
    } on AccountException catch (error) {
      phonesProblem = error;
      await _read();
    }
  }

  /// False when the server first wants the password again.
  Future<bool> block(
    RegisteredPhone phone,
    BlockReason reason, {
    String? password,
  }) async {
    await _wait(() async {
      blocked = null;
      await _keeper.block(phone, reason, password: password);
      blocked = phone;
      await _loadPhones();
    });
    if (problem?.problem != AccountProblem.passwordNeeded) return true;
    problem = null;
    _changed();
    return false;
  }

  Future<void> signOut() => _wait(() async {
    isSignedOutAlone = !await _keeper.signOut();
    account = null;
    phones = null;
    phonesProblem = null;
    blocked = null;
    _lock.lock();
  });

  Future<void> _wait(Future<void> Function() action) async {
    if (isBusy) return;
    isBusy = true;
    problem = null;
    _changed();
    try {
      await action();
    } on AccountException catch (error) {
      problem = error;
      await _read();
    } finally {
      isBusy = false;
      _changed();
    }
  }

  void _changed() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _keeper.close();
    super.dispose();
  }
}

import 'package:rescue/core/security/app_lock.dart';
import 'package:rescue/features/account/account.dart';

import 'fake_account_server.dart';
import 'memory_device_identities.dart';
import 'memory_secure_store.dart';

/// Unlocks as the test wants it.
class FakeUnlock implements DeviceUnlockAuthenticator {
  UnlockResult answer = UnlockResult.unlocked;
  int asked = 0;

  @override
  Future<UnlockResult> unlock({required String reason}) async {
    asked++;
    return answer;
  }
}

/// The account of one phone, with a pretended server, clock, and screen lock.
class AccountOnPhone {
  AccountOnPhone({
    DateTime? start,
    DateTime Function()? clock,
    DateTime Function()? phoneClock,
  }) : now = start ?? DateTime(2026, 8, 5, 12),
       _clock = clock,
       _phoneClock = phoneClock;

  /// Stands still, unless the test has a clock of its own.
  DateTime now;
  final DateTime Function()? _clock;

  /// When the one of the phone is wrong.
  final DateTime Function()? _phoneClock;
  late final server = FakeAccountServer(clock: () => _clock?.call() ?? now);
  final store = MemorySecureStore();
  final identities = MemoryDeviceIdentities();
  final unlock = FakeUnlock();
  late final lock = AppLockController(authenticator: unlock, clock: () => now);

  Future<AccountKeeper> keeper() async => keeperFor(
    server,
    store: store,
    identities: identities,
    serverId: await server.id,
    clock: _phoneClock,
  );

  /// As after a new start of the app.
  Future<AccountController> open() async {
    lock.lock();
    final controller = AccountController(
      keeper: await keeper(),
      lock: lock,
      clock: () => now,
    );
    await controller.load();
    return controller;
  }

  Future<void> signIn({String label = 'My phone'}) async =>
      (await keeper()).signIn(
        email: FakeAccountServer.email,
        password: FakeAccountServer.password,
        label: label,
      );

  Future<String> get id async => (await identities.loadOrCreate()).deviceId;
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/features/account/account.dart';

import '../../support/fake_account_server.dart';
import '../../support/memory_device_identities.dart';
import '../../support/memory_secure_store.dart';

void main() {
  late DateTime now;
  late FakeAccountServer server;
  late MemorySecureStore store;
  late MemoryDeviceIdentities identities;
  late AccountKeeper keeper;

  Future<AccountKeeper> open() async => keeperFor(
    server,
    store: store,
    identities: identities,
    serverId: await server.id,
  );

  setUp(() async {
    now = DateTime(2026, 8, 5, 12);
    server = FakeAccountServer(clock: () => now);
    store = MemorySecureStore();
    identities = MemoryDeviceIdentities();
    keeper = await open();
  });

  Future<PhoneAccount> signIn({
    String? invitation,
    String password = FakeAccountServer.password,
  }) => keeper.signIn(
    email: FakeAccountServer.email,
    password: password,
    label: 'My phone',
    invitation: invitation,
  );

  Future<String> ownId() async => (await identities.loadOrCreate()).deviceId;

  Future<AccountException> problemOf(Future<Object?> work) async {
    try {
      await work;
    } on AccountException catch (error) {
      return error;
    }
    fail('There was no problem.');
  }

  void failNext(String call, AccountProblem problem, {bool isLost = false}) =>
      server.problems[call] = [
        AccountException(problem, mayHaveHappened: isLost),
      ];

  test('signs in, proves the key, and is there after a new start', () async {
    expect(await keeper.load(), isNull);

    await signIn();

    expect(server.calls, ['signIn', 'challenge', 'register']);
    expect(server.phonesById.keys, [await ownId()]);
    expect(server.lastRegistration, {
      'type': 'device.registration.v1',
      'challenge': isA<String>(),
      'label': 'My phone',
      'platform': 'android',
      'appVersion': '0.1.0',
      'capabilities': {
        'type': 'session.capabilities.v1',
        'messageVersions': ['rescuemesh.message-envelope.v1.1'],
        'takes': ['incident.sos.created.v1'],
        'maxMessageBytes': 16384,
        'maxChunkBytes': 262144,
      },
    });
    keeper = await open();
    final account = (await keeper.load())!;
    expect(
      (account.email, account.label),
      (FakeAccountServer.email, 'My phone'),
    );
    expect(
      account.authorisation.statusAt(now),
      OfflineAuthorisationStatus.active,
    );
    // The password is nowhere on the phone.
    expect(jsonEncode(store.values), isNot(contains('lanterns')));
  });

  test('keeps nothing when a step fails', () async {
    for (final (call, problem) in [
      ('signIn', AccountProblem.noAnswer),
      ('challenge', AccountProblem.noAnswer),
      ('register', AccountProblem.tooManyDevices),
    ]) {
      failNext(call, problem);
      expect((await problemOf(signIn())).problem, problem);
      expect(await keeper.load(), isNull, reason: call);
    }
    expect(
      (await problemOf(signIn(password: 'wrong'))).problem,
      AccountProblem.wrongCredentials,
    );
  });

  test('does not believe an answer that is not for this phone', () async {
    server.isExercise = false;
    expect((await problemOf(signIn())).problem, AccountProblem.notBelieved);
    expect(await keeper.load(), isNull);
  });

  group('an invitation', () {
    setUp(() => server.hasAccount = false);

    test('makes the account and signs in', () async {
      await signIn(invitation: FakeAccountServer.invitation);
      expect(server.calls, ['join', 'challenge', 'register']);
      expect(await keeper.load(), isNotNull);
    });

    test('is used up when only the phone could not be registered', () async {
      failNext('challenge', AccountProblem.noAnswer);
      final problem = await problemOf(
        signIn(invitation: FakeAccountServer.invitation),
      );
      expect(problem.hasAccount, isTrue);
      await signIn();
      expect(await keeper.load(), isNotNull);
    });

    test('works again when the answer was lost', () async {
      // The server did it, but the phone never heard of it.
      failNext('join', AccountProblem.noAnswer, isLost: true);
      server
        ..isInvitationOpen = false
        ..hasAccount = true;
      expect(
        (await problemOf(
          signIn(invitation: FakeAccountServer.invitation),
        )).hasAccount,
        isFalse,
      );
      await signIn(invitation: FakeAccountServer.invitation);
      expect(server.calls, ['join', 'join', 'signIn', 'challenge', 'register']);
    });

    test('that is wrong never signs in by itself', () async {
      server.hasAccount = true;
      final problem = await problemOf(signIn(invitation: 'XXXX-XXXX-XXXX'));
      expect(problem.problem, AccountProblem.wrongInvitation);
      expect(server.calls, ['join']);
    });
  });

  test('renews, and learns another role', () async {
    await signIn();
    server.roles = {'org_fire': 'coordinator', 'org_water': 'volunteer'};
    now = now.add(const Duration(days: 2));

    final account = (await keeper.renew())!;

    expect(account.authorisation.snapshot.grants.map((it) => it.role), [
      OrganisationRole.coordinator,
      OrganisationRole.volunteer,
    ]);
    expect(account.authorisation.receivedAt, now);
    expect(
      (await keeper.load())!.authorisation.snapshot.toJson(),
      account.authorisation.snapshot.toJson(),
    );
  });

  test('goes on without internet, and without a password', () async {
    await signIn();
    final before = (await keeper.load())!.authorisation.snapshot.snapshotId;
    failNext('authorisation', AccountProblem.noAnswer);
    await problemOf(keeper.renew());
    expect((await keeper.load())!.hasEnded, isFalse);

    server.endSessions();
    expect(
      (await problemOf(keeper.renew())).problem,
      AccountProblem.signInNeeded,
    );
    final account = (await keeper.load())!;
    expect(account.hasEnded, isTrue);
    expect(account.authorisation.snapshot.snapshotId, before);

    await signIn();
    expect((await keeper.load())!.hasEnded, isFalse);
  });

  test('remembers how far the clock was, also after a new start', () async {
    await signIn();
    final start = now;
    now = start.add(const Duration(days: 3));
    await keeper.load();
    now = start.add(const Duration(hours: 1));
    keeper = await open();
    expect(
      (await keeper.load())!.authorisation.statusAt(now),
      OfflineAuthorisationStatus.expired,
    );
  });

  group('a blocked phone', () {
    test('loses the account, and keeps its key for an SOS', () async {
      await signIn();
      final before = await ownId();
      server.blockElsewhere(before);

      expect(
        (await problemOf(keeper.renew())).problem,
        AccountProblem.deviceRevoked,
      );

      expect(await keeper.load(), isNull);
      expect(await keeper.wasBlocked(), isTrue);
      expect(await ownId(), before);
    });

    test('learns it also when somebody signs out', () async {
      await signIn();
      server.blockElsewhere(await ownId());
      expect(await keeper.signOut(), isTrue);
      expect(await keeper.wasBlocked(), isTrue);
      expect(await keeper.load(), isNull);
    });

    test('can be used again by somebody who knows the password', () async {
      await signIn();
      final before = await ownId();
      await keeper.signOut();
      server.blockElsewhere(before);

      await signIn();

      expect(server.phonesById.keys, [before, await ownId()]);
      expect(server.phonesById[before]!.state, PhoneState.revoked);
      expect(await keeper.wasBlocked(), isFalse);
    });
  });

  test('becomes a new phone when somebody else is signed in on it', () async {
    final before = await ownId();
    failNext('register', AccountProblem.otherAccount);
    await signIn();
    expect(await ownId(), isNot(before));
    expect(await keeper.load(), isNotNull);
  });

  test('blocks another phone, with the password when it is needed', () async {
    await signIn();
    server
      ..addPhone('dev_other', 'Old phone')
      ..isPasswordFresh = false;
    final other = (await keeper.phones()).firstWhere((it) => !it.isThisPhone);

    expect(
      (await problemOf(keeper.block(other, BlockReason.lost))).problem,
      AccountProblem.passwordNeeded,
    );
    expect(server.phonesById['dev_other']!.state, PhoneState.active);
    await keeper.block(
      other,
      BlockReason.lost,
      password: FakeAccountServer.password,
    );
    expect(server.phonesById['dev_other']!.state, PhoneState.revoked);
  });

  group('signing out', () {
    setUp(signIn);

    test('tells the server', () async {
      expect(await keeper.signOut(), isTrue);
      expect(await keeper.load(), isNull);
      expect(server.phonesById.values.single.state, PhoneState.signedOut);
      expect(await keeper.signOut(), isTrue, reason: 'nobody is signed in');
    });

    test('works without internet, and says that nobody knows it', () async {
      failNext('signOut', AccountProblem.noAnswer);
      expect(await keeper.signOut(), isFalse);
      expect(await keeper.load(), isNull);
    });

    test('is not undone by a renewal at the same time', () async {
      final renewed = keeper.renew();
      final signedOut = keeper.signOut();
      await (renewed, signedOut).wait;
      expect(await keeper.load(), isNull);
      expect(await keeper.renew(), isNull);
    });
  });

  test('renews only what is old', () async {
    await signIn();
    server.calls.clear();
    const hour = Duration(hours: 1);
    await keeper.renew(olderThan: hour);
    now = now.add(const Duration(minutes: 59));
    await keeper.renew(olderThan: hour);
    expect(server.calls, isEmpty);
    now = now.add(const Duration(minutes: 1));
    await keeper.renew(olderThan: hour);
    await keeper.renew(olderThan: hour);
    expect(server.calls, ['authorisation']);
    // Nobody knows how old it is when the clock was set back.
    now = now.subtract(const Duration(days: 2));
    await keeper.renew(olderThan: hour);
    expect(server.calls, hasLength(2));
  });

  test('asks at once when the clock was ahead and is right again', () async {
    await signIn();
    final right = now;
    const hour = Duration(hours: 1);
    for (final (ahead, hadInternet) in const [
      (Duration(minutes: 30), true),
      (Duration(days: 3), true),
      // It only looked at the clock then.
      (Duration(days: 5), false),
    ]) {
      now = right;
      await keeper.renew();
      now = right.add(ahead);
      await (hadInternet ? keeper.renew() : keeper.load());
      now = right.add(const Duration(minutes: 20));
      server.calls.clear();
      final account = (await keeper.renew(olderThan: hour))!;
      expect(server.calls, ['authorisation']);
      expect(
        account.authorisation.statusAt(now),
        OfflineAuthorisationStatus.active,
      );
    }
  });

  group('something else that only this account may do', () {
    test('needs somebody who is signed in', () async {
      expect(await keeper.ask((_) async => 1), isNull);
      final account = await signIn();
      expect(await keeper.ask((own) async => own.session), account.session);
    });

    test('does not hold up signing out', () async {
      await signIn();
      final answer = Completer<int>();
      final asking = keeper.ask((_) => answer.future);
      expect(await keeper.signOut(), isTrue);
      answer.complete(1);
      expect(await asking, 1);
    });

    test('learns that the phone was blocked, or needs the password', () async {
      await signIn();
      Future<Object?> ask(AccountProblem problem) =>
          keeper.ask((_) async => throw AccountException(problem));
      await problemOf(ask(AccountProblem.noAnswer));
      expect((await keeper.load())!.hasEnded, isFalse);
      await problemOf(ask(AccountProblem.signInNeeded));
      expect((await keeper.load())!.hasEnded, isTrue);
      await problemOf(ask(AccountProblem.deviceRevoked));
      expect(await keeper.load(), isNull);
      expect(await keeper.wasBlocked(), isTrue);
    });

    test('a late answer is not about the next person', () async {
      await signIn();
      final answer = Completer<int>();
      final asking = problemOf(keeper.ask((_) => answer.future));
      await keeper.signOut();
      await signIn();
      answer.completeError(
        const AccountException(AccountProblem.deviceRevoked),
      );
      await asking;
      expect((await keeper.load())!.hasEnded, isFalse);
    });
  });

  test('an account that cannot be read is no account', () async {
    await signIn();
    store.values.updateAll((_, _) => '{"session": 1}');
    expect(await keeper.load(), isNull);
  });
}

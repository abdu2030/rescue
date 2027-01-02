import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/device_identity.dart';
import 'package:rescue/core/security/envelope_signing.dart';
import 'package:rescue/core/security/offline_authorisation.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/account/account.dart';

import 'memory_device_identities.dart';

/// Keeps one account, and signs with a real key like the real server.
class FakeAccountServer implements AccountServer {
  FakeAccountServer({required this.clock});

  static const email = 'abeba@example.org';
  static const password = 'seven green lanterns';
  static const invitation = 'AAAA-BBBB-CCCC';

  final DateTime Function() clock;
  final signer = DeviceEnvelopeSigner(
    MemoryDeviceIdentities.withSeed(
      sha256.convert(utf8.encode('rescuemesh test organisation')).bytes,
    ),
  );

  Future<String> get id async => (await signer.identity()).deviceId;

  /// What happens to the next calls with these names, instead of an answer.
  final problems = <String, List<AccountException>>{};
  final calls = <String>[];
  final phonesById = <String, RegisteredPhone>{};
  Map<String, Object?>? lastRegistration;

  bool hasAccount = true;
  bool isInvitationOpen = true;
  bool isPasswordFresh = true;
  bool isExercise = true;
  Map<String, String> roles = {'org_fire': 'responder'};

  /// The only areas for which the person may do something. None means all.
  List<String> regions = [];

  final _sessions = <String, String?>{};
  int _count = 0;

  void _note(String call, {String? session}) {
    calls.add(call);
    if (problems[call] case [final problem, ...]) {
      problems[call]!.removeAt(0);
      throw problem;
    }
    if (session == null) return;
    if (!_sessions.containsKey(session)) {
      throw const AccountException(AccountProblem.signInNeeded);
    }
    if (phonesById[_sessions[session]]?.state == PhoneState.revoked) {
      throw const AccountException(AccountProblem.deviceRevoked);
    }
  }

  String _begin(String email, String password) {
    if (!hasAccount ||
        email != FakeAccountServer.email ||
        password != FakeAccountServer.password) {
      throw const AccountException(AccountProblem.wrongCredentials);
    }
    final session = 'session ${++_count}';
    _sessions[session] = null;
    return session;
  }

  @override
  Future<String> signIn({
    required String email,
    required String password,
  }) async {
    _note('signIn');
    return _begin(email, password);
  }

  @override
  Future<String> join({
    required String email,
    required String password,
    required String invitation,
  }) async {
    _note('join');
    if (!isInvitationOpen || invitation != FakeAccountServer.invitation) {
      throw const AccountException(AccountProblem.wrongInvitation);
    }
    isInvitationOpen = false;
    hasAccount = true;
    return _begin(email, password);
  }

  @override
  Future<String> challenge(String session) async {
    _note('challenge', session: session);
    return 'challenge ${++_count}';
  }

  @override
  Future<Object?> register(
    String session,
    Map<String, Object?> registration,
    EnvelopeSignature signature,
  ) async {
    _note('register', session: session);
    final deviceId = await signerOf(registration, signature);
    if (deviceId == null || registration['challenge'] != 'challenge $_count') {
      throw const AccountException(AccountProblem.refused);
    }
    if (phonesById[deviceId]?.state == PhoneState.revoked) {
      throw const AccountException(AccountProblem.deviceRevoked);
    }
    lastRegistration = registration;
    _sessions[session] = deviceId;
    addPhone(deviceId, registration['label']! as String);
    return _snapshotFor(deviceId);
  }

  void addPhone(
    String deviceId,
    String label, {
    PhoneState state = PhoneState.active,
    DateTime? seenAt,
  }) => phonesById[deviceId] = RegisteredPhone(
    deviceId: deviceId,
    label: label,
    state: state,
    seenAt: seenAt ?? clock(),
    isThisPhone: false,
  );

  @override
  Future<Object?> authorisation(String session) async {
    _note('authorisation', session: session);
    return _snapshotFor(_sessions[session]!);
  }

  Future<Map<String, Object?>> _snapshotFor(String deviceId) async {
    final now = clock().toUtc();
    final graceEndsAt = now.add(const Duration(days: 4)).toIso8601String();
    final snapshot = {
      'type': OfflineAuthorisationSnapshot.type,
      'snapshotId': 'snap_${++_count}',
      'deviceId': deviceId,
      'accountId': 'acc_abeba',
      'exercise': isExercise,
      'issuedAt': now.toIso8601String(),
      'expiresAt': now.add(const Duration(days: 1)).toIso8601String(),
      'graceEndsAt': graceEndsAt,
      'grants': [
        for (final MapEntry(key: organisation, value: role) in roles.entries)
          {
            'organisationId': organisation,
            'organisationName': _names[organisation] ?? organisation,
            'role': role,
            'regionIds': regions,
            'expiresAt': graceEndsAt,
          },
      ],
    };
    return {
      'snapshot': snapshot,
      'signature': (await signer.signatureOf(snapshot)).toJson(),
    };
  }

  static const _names = {
    'org_fire': 'Fire brigade of Bole',
    'org_water': 'Water rescue',
  };

  @override
  Future<List<RegisteredPhone>> phones(String session) async {
    _note('phones', session: session);
    return [
      for (final phone in phonesById.values)
        RegisteredPhone(
          deviceId: phone.deviceId,
          label: phone.label,
          state: phone.state,
          seenAt: phone.seenAt,
          isThisPhone: phone.deviceId == _sessions[session],
        ),
    ];
  }

  @override
  Future<void> confirm(String session, String password) async {
    _note('confirm', session: session);
    if (password != FakeAccountServer.password) {
      throw const AccountException(AccountProblem.wrongCredentials);
    }
    isPasswordFresh = true;
  }

  @override
  Future<void> block(
    String session,
    String deviceId,
    BlockReason reason,
  ) async {
    _note('block', session: session);
    if (!isPasswordFresh) {
      throw const AccountException(AccountProblem.passwordNeeded);
    }
    blockElsewhere(deviceId);
  }

  void blockElsewhere(String deviceId) => addPhone(
    deviceId,
    phonesById[deviceId]!.label,
    state: PhoneState.revoked,
  );

  void endSessions() => _sessions.clear();

  @override
  Future<void> signOut(String session) async {
    _note('signOut', session: session);
    final deviceId = _sessions.remove(session);
    if (deviceId == null) return;
    addPhone(
      deviceId,
      phonesById[deviceId]!.label,
      state: PhoneState.signedOut,
    );
  }

  @override
  void close() {}
}

/// The rules of the app on top of [server].
AccountKeeper keeperFor(
  FakeAccountServer server, {
  required SecureKeyValueStore store,
  required DeviceIdentityRepository identities,
  required String serverId,
  DateTime Function()? clock,
}) => AccountKeeper(
  server: server,
  store: SecureAccountStore(store),
  identities: identities,
  describe: () async => (
    platform: 'android',
    appVersion: '0.1.0',
    capabilities: const PhoneCapabilities.ofThisVersion(
      takes: {'incident.sos.created.v1'},
    ),
  ),
  keys: ServerKeys(serverId),
  isExercise: true,
  clock: clock ?? server.clock,
);

import 'dart:io';

import 'package:rescue/app/config/app_environment.dart';
import 'package:rescue/core/network/server_connection.dart';
import 'package:rescue/core/protocol/message_envelope.dart';
import 'package:rescue/core/protocol/phone_capabilities.dart';
import 'package:rescue/core/security/server_keys.dart';
import 'package:rescue/features/account/account.dart';
import 'package:rescue/features/server_upload/server_upload.dart';
import 'package:rescue/features/shared_incidents/shared_incidents.dart';
import 'package:rescue/features/synchronisation/synchronisation.dart';
import 'package:rescue_device/device_reading.dart';

import 'memory_secure_store.dart';
import 'stored_phone.dart';

/// A phone that talks with the real server at [address], with the real storage
/// and the real exchange of the app.
class MemberPhone {
  MemberPhone(
    int seed, {
    required this.address,
    required this.serverId,
    DateTime Function() clock = DateTime.now,
  }) : phone = StoredPhone(
         seed,
         centreKey: config.centreKey,
         clock: clock,
         provenTrustLevel: (deviceId) async => deviceId == serverId
             ? SenderTrustLevel.organisation
             : SenderTrustLevel.guest,
       ) {
    openAgain();
  }

  static const config = AppEnvironmentConfig(
    environment: AppEnvironment.development,
    apiBaseUri: null,
  );

  final Uri address;
  final String serverId;
  final StoredPhone phone;
  final _secureStore = MemorySecureStore();
  late AccountKeeper account;
  late StoredSyncStock stock;
  late OrganisationSync sync;
  bool _isOpen = false;

  ServerKeys get _keys => ServerKeys(serverId);

  /// The app is closed and opened. Only what is stored is still there.
  void openAgain() {
    if (_isOpen) sync.dispose();
    _isOpen = true;
    account = AccountKeeper(
      server: HttpAccountServer(ServerConnection(address)),
      store: SecureAccountStore(_secureStore),
      identities: phone.identities,
      describe: () async => (
        platform: 'android',
        appVersion: '0.1.0',
        capabilities: PhoneCapabilities.ofThisVersion(
          takes: await phone.inbox.takes(),
        ),
      ),
      keys: _keys,
      isExercise: true,
      clock: phone.clock,
    );
    stock = StoredSyncStock(
      phone.store,
      signer: phone.signer,
      isExercise: true,
      clock: phone.clock,
    );
    sync = OrganisationSync(
      openStock: () async => stock,
      server: HttpSyncServer(ServerConnection(address), keys: _keys),
      account: account,
      readDevice: () async =>
          const DeviceReading(internet: InternetAccess.working),
      usesLittleData: () => false,
      onChange: () {},
      clock: phone.clock,
    );
  }

  /// Until nothing waits any more. After a problem it tries again at once, and
  /// calls [beforeNextTry].
  Future<void> upload({Future<void> Function()? beforeNextTry}) async {
    final watch = Stopwatch()..start();
    while (true) {
      final stock = StoredUploadStock(
        phone.database,
        inbox: phone.inbox,
        outgoing: phone.outgoing,
        clock: phone.clock,
      );
      if ((await stock.load()).isEmpty) return;
      if (watch.elapsed > const Duration(seconds: 30)) {
        throw StateError('The server does not take everything.');
      }
      final uploads = ServerUploads(
        openStock: () async => stock,
        server: HttpCoordinationServer(
          ServerConnection(address),
          signer: phone.signer,
        ),
        readInternet: () async => InternetAccess.working,
        onChange: () {},
        clock: phone.clock,
      );
      await uploads.workOnce();
      uploads.dispose();
      await beforeNextTry?.call();
    }
  }

  /// Everything that the server told about its organisation.
  Future<Map<String, String>> news() async => {
    for (final row
        in await phone.database
            .customSelect('SELECT subject, message FROM sync_subjects')
            .get())
      row.read('subject'): row.read('message'),
  };

  Future<void> close() async {
    sync.dispose();
    await phone.close();
  }
}

/// What only an administrator can do, without the line of the phones.
class Office {
  Office(Uri server, this.session, this.organisationId)
    : _connection = ServerConnection(server),
      _accounts = HttpAccountServer(ServerConnection(server));

  final ServerConnection _connection;
  final HttpAccountServer _accounts;
  final String session;
  final String organisationId;

  void close() => _connection.close();

  Future<Object?> _send(
    String method,
    List<String> path, [
    Object? body,
  ]) async {
    final answer = await _connection.send(
      method,
      ['api', 'organisations', organisationId, ...path],
      body: body,
      session: session,
    );
    if (answer.status >= HttpStatus.badRequest) {
      throw StateError('$method $path: ${answer.status} ${answer.json}');
    }
    return answer.json;
  }

  /// Returns the code for [email].
  Future<String> invite(String email, {String role = 'responder'}) async {
    final body = {'email': email, 'role': role};
    return (await _send('POST', ['invitations'], body) as Map)['code']
        as String;
  }

  Future<void> setAreas(String accountId, List<String> regionIds) =>
      _send('PUT', ['members', accountId, 'regions'], {'regionIds': regionIds});

  Future<void> removeMember(String accountId) =>
      _send('DELETE', ['members', accountId]);

  Future<void> block(String deviceId) =>
      _accounts.block(session, deviceId, BlockReason.lost);
}

/// What the office asks somebody to do about an emergency. The app cannot write
/// it yet, so it goes the way of everything else that a member says.
NewCommand assignmentFor(
  String assigneeId,
  String incidentId, {
  required String by,
  required String organisationId,
  String? regionId,
  bool isOpen = true,
}) {
  // One for each person and emergency.
  final id =
      assigneeId.substring(4).padLeft(32, '0').substring(16) +
      incidentId.substring(20);
  return NewCommand(
    accountId: by,
    organisationId: organisationId,
    regionId: regionId,
    subject: 'assignment/$id',
    payloadType: PayloadType.assignmentChanged,
    trustLevel: SenderTrustLevel.responder,
    payload: {
      'accountId': by,
      'assignmentId': 'task_$id',
      'assigneeId': assigneeId,
      'incidentId': incidentId,
      'isOpen': isOpen,
      'title': 'Check the bridge',
      'place': 'Bole, near the river',
    },
  );
}

NewCommand noteAbout(
  String incidentId,
  String note, {
  required String by,
  required String organisationId,
  String? regionId,
}) => NewCommand.incidentChange(
  IncidentChange(accountId: by, incidentId: incidentId, note: note),
  organisationId: organisationId,
  regionId: regionId,
);

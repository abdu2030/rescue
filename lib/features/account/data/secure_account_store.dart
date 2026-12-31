import 'dart:convert';

import '../../../core/security/device_identity.dart';
import '../../../core/security/offline_authorisation.dart';
import '../domain/account_keeper.dart';

/// Keeps the account next to the device key, in the secure storage of the phone.
class SecureAccountStore implements AccountStore {
  const SecureAccountStore(this._store);

  static const _accountKey = 'rescuemesh.account.v1';
  static const _blockedKey = 'rescuemesh.account.blocked';

  final SecureKeyValueStore _store;

  @override
  Future<PhoneAccount?> read() async {
    final text = await _store.read(_accountKey);
    if (text == null) return null;
    try {
      return _decode(jsonDecode(text));
    } on FormatException {
      // Signing in again is all that is lost.
      return null;
    }
  }

  @override
  Future<void> write(PhoneAccount account) =>
      _store.write(_accountKey, jsonEncode(_encode(account)));

  @override
  Future<void> delete() => _store.delete(_accountKey);

  @override
  Future<bool> wasBlocked() async => await _store.read(_blockedKey) != null;

  @override
  Future<void> noteBlocked({required bool wasBlocked}) => wasBlocked
      ? _store.write(_blockedKey, 'yes')
      : _store.delete(_blockedKey);

  static Map<String, Object?> _encode(PhoneAccount account) {
    final OfflineAuthorisation(:snapshot, :receivedAt, :seenAt) =
        account.authorisation;
    return {
      'session': account.session,
      'email': account.email,
      'label': account.label,
      'hasEnded': account.hasEnded,
      'receivedAt': receivedAt.toUtc().toIso8601String(),
      'seenAt': seenAt.toUtc().toIso8601String(),
      'snapshot': snapshot.toJson(),
    };
  }

  static PhoneAccount _decode(Object? json) {
    if (json case {
      'session': final String session,
      'email': final String email,
      'label': final String label,
      'hasEnded': final bool hasEnded,
      'receivedAt': final String receivedAt,
      'seenAt': final String seenAt,
      'snapshot': final Map<String, Object?> snapshot,
    }) {
      return PhoneAccount(
        session: session,
        email: email,
        label: label,
        hasEnded: hasEnded,
        authorisation: OfflineAuthorisation(
          OfflineAuthorisationSnapshot.fromJson(snapshot),
          receivedAt: DateTime.parse(receivedAt),
          seenAt: DateTime.parse(seenAt),
        ),
      );
    }
    throw const FormatException('The account is malformed.');
  }
}

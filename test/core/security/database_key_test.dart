import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/security/database_key.dart';

import '../../support/memory_secure_store.dart';

void main() {
  test('creates one random key and reuses it', () async {
    final store = MemorySecureStore();
    final keys = SecureStorageDatabaseKeyRepository(store: store);

    final first = await keys.loadOrCreate(databaseExists: false);
    final second = await keys.loadOrCreate(databaseExists: true);
    final other = await SecureStorageDatabaseKeyRepository(
      store: MemorySecureStore(),
    ).loadOrCreate(databaseExists: false);

    expect(first.sqlCipherLiteral, matches(RegExp(r"^x'[0-9a-f]{64}'$")));
    expect(second.sqlCipherLiteral, first.sqlCipherLiteral);
    expect(other.sqlCipherLiteral, isNot(first.sqlCipherLiteral));
  });

  test('never replaces the missing key of an existing database', () async {
    final store = MemorySecureStore();
    final keys = SecureStorageDatabaseKeyRepository(store: store);

    await expectLater(
      keys.loadOrCreate(databaseExists: true),
      throwsA(isA<DatabaseKeyMissingException>()),
    );
    expect(store.values, isEmpty);
  });

  test('does not reveal the key when printed', () async {
    final key = DatabaseKey(List.filled(32, 0xC7));

    expect('$key', isNot(contains('c7')));
  });
}

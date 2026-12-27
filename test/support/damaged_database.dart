import 'dart:io';
import 'dart:math';

const databasePageSize = 4096;

/// Changes some bytes of one page, counted from 1 as SQLite does.
void damagePage(File database, int page) {
  final random = Random(page);
  final bytes = database.readAsBytesSync();
  for (var i = 0; i < 64; i++) {
    bytes[(page - 1) * databasePageSize + random.nextInt(databasePageSize)] ^=
        0xff;
  }
  database.writeAsBytesSync(bytes);
}

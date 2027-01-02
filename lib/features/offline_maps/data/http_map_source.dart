import 'dart:io';

import '../../../core/network/server_connection.dart';
import '../domain/map_edition.dart';
import '../domain/map_source.dart';

class HttpMapSource implements MapSource {
  const HttpMapSource(this._connection);

  final ServerConnection _connection;

  @override
  Stream<List<int>> read(MapEdition edition, {required int from}) => _connection
      .restOfFile(
        ['api', 'mobile', 'downloads', ...edition.path.split('/')],
        from: from,
        length: edition.bytes,
      )
      .handleError(
        (Object error) => throw switch (error) {
          FileNotGivenException(:final status, :final comeAgainAfter) =>
            MapNotLoadedException(
              isGone: const {
                HttpStatus.notFound,
                HttpStatus.gone,
                HttpStatus.requestedRangeNotSatisfiable,
              }.contains(status),
              comeAgainAfter: comeAgainAfter,
            ),
          _ => const MapNotLoadedException(),
        },
      );

  @override
  void close() => _connection.close();
}

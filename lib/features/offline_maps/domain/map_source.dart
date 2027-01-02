import 'map_edition.dart';

/// Where the files of the maps come from.
abstract interface class MapSource {
  /// The bytes of the file from [from] on, to its end. Throws a
  /// [MapNotLoadedException] when they end before.
  Stream<List<int>> read(MapEdition edition, {required int from});

  /// Ends what is being read.
  void close();
}

class MapNotLoadedException implements Exception {
  const MapNotLoadedException({this.isGone = false, this.comeAgainAfter});

  /// The server answered that it does not have this file any more.
  final bool isGone;

  /// What the server asked for.
  final Duration? comeAgainAfter;

  @override
  String toString() => 'MapNotLoadedException';
}

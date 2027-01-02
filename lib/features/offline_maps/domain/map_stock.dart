import 'map_edition.dart';
import 'shown_map.dart';

/// What a file of a map is for.
enum MapState {
  /// Not complete, or not checked yet. Nothing uses it.
  loading,

  /// The one that the app shows.
  active,

  /// The one that the app showed before. It is kept for the way back.
  earlier,

  /// It was not what the server described, twice. Its file is deleted.
  damaged,

  /// The person went back to the earlier one. Its file is deleted.
  returned,

  /// The server took back the map of this area. The [active] one stays for some
  /// time, with a warning.
  withdrawn,
}

/// What a person wants to spend on loading a map.
enum MapWish {
  /// The phone updates a saved map by itself. That must never be in the way.
  byItself,

  /// Over Wi-Fi.
  wanted,

  /// Over mobile data too. It counts for this one file.
  alsoMobile,

  paused,
}

class StoredMap {
  const StoredMap({
    required this.edition,
    required this.state,
    required this.since,
    this.wish = MapWish.wanted,
    this.loadedBytes = 0,
    this.isRetry = false,
  });

  final MapEdition edition;
  final MapState state;

  /// When it came into this state.
  final DateTime since;
  final MapWish wish;

  /// They are safe on the disk.
  final int loadedBytes;

  /// The last file was damaged.
  final bool isRetry;

  String get areaId => edition.areaId;
}

/// The maps in the storage of this phone: of each area at most one in each state.
abstract interface class MapStock {
  Future<List<StoredMap>> load();

  /// The [MapState.active] ones, with what somebody needs to draw them.
  Future<List<ShownMap>> shown();

  /// Takes the place of what was loading for this area.
  Future<void> begin(
    MapEdition edition, {
    required MapWish wish,
    bool isRetry = false,
  });

  Future<void> want(String areaId, MapWish wish);

  /// Adds [bytes] to the file that is loading. When they end with an error, what
  /// came before it stays. [onLoaded] gets the length of the file.
  Future<void> append(
    String areaId,
    Stream<List<int>> bytes, {
    required void Function(int loadedBytes) onLoaded,
  });

  /// The only way for a file to become a map that the app shows. Checks all of it
  /// first, and then changes everything in one step. The map that was shown until
  /// then becomes the earlier one.
  ///
  /// Returns false when the file is not what the server described. Then nothing
  /// changed.
  Future<bool> activate(String areaId);

  /// Gives up what is loading, because it is damaged.
  Future<void> refuse(String areaId);

  /// Shows the earlier map again. Returns false when there is none, or when it is
  /// damaged.
  Future<bool> goBack(String areaId);

  /// Notes that the server took back what it offered, and ends what is loading.
  Future<void> withdraw(String areaId);

  /// Removes only what is [only] so, or everything of this area.
  Future<void> remove(String areaId, {MapState? only});
}

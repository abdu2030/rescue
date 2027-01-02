import 'package:flutter/foundation.dart';

import '../../domain/map_area.dart';
import '../../domain/map_downloads.dart';

/// What the page shows of the maps on this phone, and what a person can do with
/// them.
class MapsController extends ChangeNotifier {
  MapsController(this._downloads, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  final MapDownloads _downloads;
  final DateTime Function() _clock;
  bool _isDisposed = false;

  DateTime get now => _clock();
  bool get isLoading => _downloads.isLoading;
  bool get hasFailed => _downloads.hasFailed;
  bool get knowsOffers => _downloads.knowsOffers;
  DateTime? get nextTryAt => _downloads.nextTryAt;

  List<MapArea> get saved => [
    for (final area in _downloads.areas)
      if (area.isOnPhone) area,
  ];

  List<MapArea> get others => [
    for (final area in _downloads.areas)
      if (!area.isOnPhone) area,
  ];

  /// Whether loading something now could cost money.
  Future<bool> get wouldCostMoney => _downloads.wouldCostMoney;

  /// The downloads changed.
  void show() {
    if (!_isDisposed) notifyListeners();
  }

  /// Free space and battery change without a word.
  void look() => _downloads.offersChanged();

  Future<void> load(MapArea area, {bool alsoMobile = false}) =>
      _downloads.load(area.id, alsoMobile: alsoMobile);

  Future<void> pause(MapArea area) => _downloads.pause(area.id);

  Future<void> stop(MapArea area) => _downloads.stop(area.id);

  Future<void> remove(MapArea area) => _downloads.remove(area.id);

  Future<void> goBack(MapArea area) => _downloads.goBack(area.id);

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

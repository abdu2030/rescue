import 'dart:async';
import 'dart:math';

import 'package:rescue_device/device_reading.dart';

import '../../../core/device/supply_level.dart';
import '../../../core/network/retry_pause.dart';
import 'map_area.dart';
import 'map_edition.dart';
import 'map_source.dart';
import 'map_stock.dart';
import 'shown_map.dart';

/// What the server offers, as far as this phone knows. Without [isComplete],
/// something may be missing.
typedef MapOffers = ({List<MapEdition> editions, bool isComplete});

/// Loads the maps that a person wants to have without internet, and keeps them
/// up to date. See `docs/protocol/map-packages-v1.md`.
class MapDownloads {
  MapDownloads({
    required Future<MapStock> Function() openStock,
    required MapSource source,
    required Future<MapOffers> Function() readOffers,
    required Future<DeviceReading> Function() readDevice,
    required void Function() onChange,
    DateTime Function() clock = DateTime.now,
    Random? random,
  }) : _openStock = openStock,
       _source = source,
       _readOffers = readOffers,
       _readDevice = readDevice,
       _onChange = onChange,
       _clock = clock,
       _pause = RetryPause(clock: clock, random: random);

  /// For so long a person can go back to the map before.
  static const keepsEarlierFor = Duration(days: 7);

  /// For so long a map stays that the server took back. By mistake it could take
  /// back all maps in the middle of an emergency.
  static const keepsWithdrawnFor = Duration(days: 7);

  /// While something waits for battery or room, which nobody announces.
  static const _looksEvery = Duration(minutes: 5);

  /// After so many bytes the battery may be low, or the network another one.
  static const _looksAfterBytes = 4 * 1024 * 1024;

  final Future<MapStock> Function() _openStock;
  final MapSource _source;
  final Future<MapOffers> Function() _readOffers;
  final Future<DeviceReading> Function() _readDevice;
  final void Function() _onChange;
  final DateTime Function() _clock;
  final RetryPause _pause;

  MapStock? _stock;
  InternetAccess? _internet;
  Timer? _next;
  bool _isOn = false;
  Future<void> _work = Future.value();
  bool _isWorking = false;
  bool _isStale = false;
  bool _isDisposed = false;

  /// What people asked for goes one after the other, and before the work.
  Future<void> _lastTurn = Future.value();
  int _commands = 0;

  /// By name. Areas without a map on this phone are among them.
  List<MapArea> get areas => _areas;
  List<MapArea> _areas = const [];

  /// Whether this phone ever got the whole list of the server.
  bool get knowsOffers => _knowsOffers;
  bool _knowsOffers = false;

  /// Nothing is known before the first look.
  bool get isLoading => _isLoading;
  bool _isLoading = true;

  /// The storage of this phone did not do what it should.
  bool get hasFailed => _hasFailed;
  bool _hasFailed = false;

  /// After a problem on the way. Null while nothing has to wait for it.
  DateTime? get nextTryAt => _pause.endsAt;

  /// While the app is visible it also updates maps by itself. What a person asked
  /// for goes on behind other apps, as long as Android lets it.
  void turn({required bool isOn}) {
    if (isOn == _isOn) return;
    _isOn = isOn;
    _next?.cancel();
    if (isOn) unawaited(_wake());
  }

  /// The phone may have got a new list from the server.
  void offersChanged() => unawaited(_wake());

  /// Mobile data instead of Wi-Fi ends a download in any case, because Android
  /// ends its connection.
  void internetChanged() => unawaited(_wake());

  /// Whether loading something now could cost money.
  Future<bool> get wouldCostMoney async {
    final device = await _readDevice();
    return device.internet != InternetAccess.none && (device.isMetered ?? true);
  }

  /// Loads the map of an area, or goes on with it. [alsoMobile] is only for
  /// somebody who was told how large it is.
  Future<void> load(String areaId, {required bool alsoMobile}) =>
      _do((stock) async {
        final wish = alsoMobile ? MapWish.alsoMobile : MapWish.wanted;
        final stored = await stock.load();
        if (stored.any((it) => it.areaId == areaId && _isLoadingOne(it))) {
          await stock.want(areaId, wish);
        } else {
          final offer = (await _readOffers()).editions
              .where((it) => it.areaId == areaId && !it.hasEnded(_clock()))
              .firstOrNull;
          if (offer != null) await stock.begin(offer, wish: wish);
        }
        // The person may know that the network works again.
        _pause
          ..end()
          ..forgetFailures();
      });

  Future<void> pause(String areaId) =>
      _do((stock) => stock.want(areaId, MapWish.paused));

  /// Gives up what is loading, and keeps the map that is there.
  Future<void> stop(String areaId) =>
      _do((stock) => stock.remove(areaId, only: MapState.loading));

  Future<void> remove(String areaId) => _do((stock) => stock.remove(areaId));

  Future<void> goBack(String areaId) => _do((stock) => stock.goBack(areaId));

  /// The maps that the app can draw now. Empty when the storage does not open.
  Future<List<ShownMap>> shown() async {
    try {
      return await (_stock ??= await _openStock()).shown();
    } on Object {
      return const [];
    }
  }

  /// When nothing uses the storage any more, after [dispose].
  Future<void> get ended => Future.wait([_lastTurn, _work]);

  void dispose() {
    _isDisposed = true;
    _isOn = false;
    _next?.cancel();
    _pause.end();
    _source.close();
  }

  Future<void> _do(Future<void> Function(MapStock stock) action) async {
    _commands++;
    _source.close();
    final turn = _lastTurn.then((_) async {
      await _work;
      await action(_stock ??= await _openStock());
    });
    _lastTurn = turn.then<void>((_) {}, onError: (_) {});
    try {
      await turn;
      _hasFailed = false;
    } on Object {
      _hasFailed = true;
    } finally {
      _commands--;
    }
    await _look();
    unawaited(_wake());
  }

  /// Shows what changed, without waiting for a download.
  Future<void> _look() async {
    try {
      final stock = _stock ??= await _openStock();
      await _show(await stock.load(), await _readOffers(), await _readDevice());
    } on Object {
      _hasFailed = true;
      if (!_isDisposed) _onChange();
    }
  }

  Future<void> _wake() {
    _isStale = true;
    return _isWorking ? _work : _work = _workOn();
  }

  bool get _mayWork => !_isDisposed && _commands == 0;

  Future<void> _workOn() async {
    _isWorking = true;
    _next?.cancel();
    try {
      while (_isStale && _mayWork) {
        _isStale = false;
        await _round();
      }
    } on MapNotLoadedException catch (error) {
      // Somebody may have ended it on purpose.
      if (_mayWork) _rest(asked: error.comeAgainAfter, isLongest: error.isGone);
    } on Object {
      // The storage may be full or damaged. Trying the same over and over would
      // use up the battery.
      _hasFailed = true;
      if (_mayWork) _rest();
    } finally {
      _isWorking = false;
      if (_mayWork && _pause.isOn) await _look();
      if (!_isDisposed) _onChange();
    }
  }

  Future<void> _round() async {
    final stock = _stock ??= await _openStock();
    final offers = await _readOffers();
    var device = await _readDevice();
    if (_isBetter(_internet, device.internet)) {
      _pause
        ..end()
        ..forgetFailures();
    }
    _internet = device.internet;
    await _agree(stock, offers, device);

    var stored = await stock.load();
    final needsRoom = stored.any(
      (it) => _isLoadingOne(it) && _holdOf(it, device) == MapHold.room,
    );
    final earlier = stored.where((it) => it.state == MapState.earlier);
    if (needsRoom && earlier.isNotEmpty) {
      for (final map in earlier) {
        await stock.remove(map.areaId, only: MapState.earlier);
      }
      stored = await stock.load();
      device = await _readDevice();
    }
    _hasFailed = false;
    final next = await _show(stored, offers, device);
    if (next != null) {
      await _load(stock, next);
      _isStale = true;
    } else if (stored.any(_isLoadingOne) && !_isDisposed) {
      _next = Timer(_looksEvery, () => unawaited(_wake()));
    }
  }

  /// Brings what is stored in line with what the server offers.
  Future<void> _agree(
    MapStock stock,
    MapOffers offers,
    DeviceReading device,
  ) async {
    final now = _clock();
    final byArea = <String, List<StoredMap>>{};
    for (final map in await stock.load()) {
      byArea.putIfAbsent(map.areaId, () => []).add(map);
    }
    for (final MapEntry(key: areaId, value: maps) in byArea.entries) {
      final offer = offers.editions
          .where((it) => it.areaId == areaId)
          .firstOrNull;
      StoredMap? inState(MapState state) =>
          maps.where((it) => it.state == state).firstOrNull;
      final active = inState(MapState.active);
      final withdrawn = inState(MapState.withdrawn);
      if (offer == null) {
        if (!offers.isComplete) continue;
        if (active == null ||
            withdrawn != null &&
                now.difference(withdrawn.since) >= keepsWithdrawnFor) {
          await stock.remove(areaId);
        } else if (withdrawn == null) {
          await stock.withdraw(areaId);
        }
        continue;
      }
      if (withdrawn != null) {
        await stock.remove(areaId, only: MapState.withdrawn);
      }
      if (inState(MapState.earlier) != null &&
          active != null &&
          now.difference(active.since) >= keepsEarlierFor) {
        await stock.remove(areaId, only: MapState.earlier);
      }
      if (offer.hasEnded(now)) continue;
      final highest = maps.map((it) => it.edition.version).reduce(max);
      if (offer.version <= highest) continue;
      if (inState(MapState.loading) case final loading?) {
        // The server may not have the other file any more. Nobody agreed to what
        // the new one costs.
        await stock.begin(
          offer,
          wish: loading.wish == MapWish.alsoMobile
              ? MapWish.wanted
              : loading.wish,
        );
      } else if (_isOn && active != null) {
        final update = StoredMap(
          edition: offer,
          state: MapState.loading,
          since: now,
          wish: MapWish.byItself,
        );
        if (_holdOf(update, device) == null) {
          await stock.begin(offer, wish: MapWish.byItself);
        }
      }
    }
  }

  /// Returns what can be loaded now: first what somebody asked for, and then what
  /// began first.
  Future<StoredMap?> _show(
    List<StoredMap> stored,
    MapOffers offers,
    DeviceReading device,
  ) async {
    final queue = stored.where(_isLoadingOne).toList()
      ..sort((a, b) {
        int rank(StoredMap it) => it.wish == MapWish.byItself ? 1 : 0;
        final order = rank(a).compareTo(rank(b));
        return order != 0 ? order : a.since.compareTo(b.since);
      });
    final holds = {for (final it in queue) it.areaId: _holdOf(it, device)};
    final next = queue
        .where((it) => holds[it.areaId] == null)
        .where((it) => _isOn || it.wish != MapWish.byItself)
        .firstOrNull;
    _areas = areasOf(
      stored,
      offers.editions,
      now: _clock(),
      holds: {
        for (final MapEntry(key: areaId, value: hold) in holds.entries)
          areaId: hold ?? (areaId == next?.areaId ? null : MapHold.turn),
      },
    );
    _knowsOffers = offers.isComplete;
    _isLoading = false;
    if (!_isDisposed) _onChange();
    return next;
  }

  static bool _isLoadingOne(StoredMap map) => map.state == MapState.loading;

  /// Why this one cannot go on. Null when it can.
  MapHold? _holdOf(StoredMap map, DeviceReading device) {
    if (map.wish == MapWish.paused) return MapHold.paused;
    if (map.loadedBytes < map.edition.bytes) {
      if (device.internet == InternetAccess.none) return MapHold.internet;
      if ((device.isMetered ?? true) && map.wish != MapWish.alsoMobile) {
        return MapHold.wifi;
      }
    }
    // An SOS may need the battery and the room. An update can also wait longer.
    final canWait = map.wish == MapWish.byItself;
    final battery = batteryLevelOf(device);
    if (battery == SupplyLevel.critical ||
        canWait && battery == SupplyLevel.low) {
      return MapHold.battery;
    }
    final rest = map.edition.bytes - map.loadedBytes;
    final kept = canWait ? lowSpaceBytes : criticalSpaceBytes;
    if (device.freeBytes case final free? when rest > 0 && free - rest < kept) {
      return MapHold.room;
    }
    return _pause.isOn ? MapHold.server : null;
  }

  Future<void> _load(MapStock stock, StoredMap map) async {
    final MapEdition(:bytes) = map.edition;
    var loaded = map.loadedBytes;
    if (loaded < bytes) {
      await stock.append(
        map.areaId,
        _restOf(map),
        onLoaded: (length) {
          // The line works, so the next break is a new one.
          _pause.forgetFailures();
          final isVisible = length * 100 ~/ bytes != loaded * 100 ~/ bytes;
          loaded = length;
          if (isVisible) _showProgress(map, loaded);
        },
      );
      if (loaded < bytes) {
        // It would go on like this for ever.
        if (loaded == map.loadedBytes && _mayWork) {
          throw const MapNotLoadedException();
        }
        return;
      }
    }
    _showProgress(map, loaded);
    if (await stock.activate(map.areaId)) return;
    if (map.isRetry) return stock.refuse(map.areaId);
    // Something may have gone wrong on this phone. Nobody agreed to pay for it
    // twice.
    await stock.begin(
      map.edition,
      wish: map.wish == MapWish.alsoMobile ? MapWish.wanted : map.wish,
      isRetry: true,
    );
  }

  /// Ends early when something else is more important.
  Stream<List<int>> _restOf(StoredMap map) async* {
    if (!_mayWork) return;
    var unseen = 0;
    await for (final part in _source.read(map.edition, from: map.loadedBytes)) {
      yield part;
      if (!_mayWork) return;
      unseen += part.length;
      if (unseen < _looksAfterBytes) continue;
      unseen = 0;
      if (_holdOf(map, await _readDevice()) != null) return;
    }
  }

  void _showProgress(StoredMap map, int loadedBytes) {
    _areas = [
      for (final area in _areas)
        area.id == map.areaId ? area.withLoaded(loadedBytes) : area,
    ];
    if (!_isDisposed) _onChange();
  }

  static bool _isBetter(InternetAccess? before, InternetAccess? now) =>
      before != null && now != null && now.index > before.index;

  void _rest({Duration? asked, bool isLongest = false}) => _pause.begin(
    () => unawaited(_wake()),
    asked: asked,
    isLongest: isLongest,
  );
}

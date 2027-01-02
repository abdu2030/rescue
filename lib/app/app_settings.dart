import 'package:material_ui/material_ui.dart';

import '../core/security/device_identity.dart';
import '../features/position/position.dart';

/// How the person wants to use the app on this phone.
///
/// They are kept in the store that is there already. When it does not open, the
/// app uses the usual settings, because an SOS must not wait for them.
class AppSettings extends ChangeNotifier {
  AppSettings(this._store);

  static const _displayKey = 'rescuemesh.settings.display';
  static const _handKey = 'rescuemesh.settings.hand';
  static const _searchKey = 'rescuemesh.settings.search';
  static const _dataKey = 'rescuemesh.settings.data';
  static const _sosPositionKey = 'rescuemesh.settings.sosPosition';
  static const _left = 'left';
  static const _right = 'right';
  static const _on = 'on';
  static const _off = 'off';

  final SecureKeyValueStore _store;
  ThemeMode _display = ThemeMode.light;
  bool _isLeftHanded = false;
  bool? _searchesForPhones;
  bool _usesLittleData = false;
  PositionChoice _sosPosition = PositionChoice.exact;
  Future<void>? _loading;
  bool _isNotKept = false;

  /// The keys of what the person chose before [load] was complete.
  final _changed = <String>{};
  bool _isDisposed = false;

  ThemeMode get display => _display;

  /// Puts the SOS key into the left corner.
  bool get isLeftHanded => _isLeftHanded;

  /// False when the person does not want this phone to look for others. Null
  /// until that is known, so that the radio does not start too early.
  bool? get searchesForPhones => _searchesForPhones;

  /// Whether mobile data costs this person too much for more than what has to be
  /// sent.
  bool get usesLittleData => _usesLittleData;

  /// How exactly an SOS says where the person is.
  PositionChoice get sosPosition => _sosPosition;

  /// As [sosPosition], for an SOS in the first moment of the app. Nobody who chose
  /// to give no position may give one because the phone was slow.
  Future<PositionChoice> readSosPosition() async {
    await _loading;
    return _sosPosition;
  }

  /// True when the last choice is lost as soon as the app closes.
  bool get isNotKept => _isNotKept;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final display = await _store.read(_displayKey);
      final hand = await _store.read(_handKey);
      final search = await _store.read(_searchKey);
      final data = await _store.read(_dataKey);
      final position = await _store.read(_sosPositionKey);
      if (!_changed.contains(_displayKey)) {
        _display = ThemeMode.values.asNameMap()[display] ?? _display;
      }
      if (!_changed.contains(_handKey)) _isLeftHanded = hand == _left;
      if (!_changed.contains(_dataKey)) _usesLittleData = data == _on;
      if (!_changed.contains(_sosPositionKey)) {
        _sosPosition =
            PositionChoice.values.asNameMap()[position] ?? _sosPosition;
      }
      _searchesForPhones ??= search != _off;
    } on Object {
      _searchesForPhones ??= true;
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> showAs(ThemeMode display) {
    _display = display;
    return _keep(_displayKey, display.name);
  }

  Future<void> useHand({required bool isLeft}) {
    _isLeftHanded = isLeft;
    return _keep(_handKey, isLeft ? _left : _right);
  }

  Future<void> searchForPhones({required bool isOn}) {
    _searchesForPhones = isOn;
    return _keep(_searchKey, isOn ? _on : _off);
  }

  Future<void> useLittleData({required bool isOn}) {
    _usesLittleData = isOn;
    return _keep(_dataKey, isOn ? _on : _off);
  }

  Future<void> giveInSos(PositionChoice position) {
    _sosPosition = position;
    return _keep(_sosPositionKey, position.name);
  }

  Future<void> _keep(String key, String value) async {
    _changed.add(key);
    notifyListeners();
    var hasFailed = false;
    try {
      await _store.write(key, value);
    } on Object {
      hasFailed = true;
    }
    if (_isDisposed || hasFailed == _isNotKept) return;
    _isNotKept = hasFailed;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

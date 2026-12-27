import 'package:material_ui/material_ui.dart';

import '../core/security/device_identity.dart';

/// How the person wants to use the app on this phone.
///
/// They are kept in the store that is there already. When it does not open, the
/// app uses the usual settings, because an SOS must not wait for them.
class AppSettings extends ChangeNotifier {
  AppSettings(this._store);

  static const _displayKey = 'rescuemesh.settings.display';
  static const _handKey = 'rescuemesh.settings.hand';
  static const _left = 'left';
  static const _right = 'right';

  final SecureKeyValueStore _store;
  ThemeMode _display = ThemeMode.light;
  bool _isLeftHanded = false;
  bool _isNotKept = false;
  bool _isChanged = false;
  bool _isDisposed = false;

  ThemeMode get display => _display;

  /// Puts the SOS key into the left corner.
  bool get isLeftHanded => _isLeftHanded;

  /// True when the last choice is lost as soon as the app closes.
  bool get isNotKept => _isNotKept;

  Future<void> load() async {
    try {
      final display = await _store.read(_displayKey);
      final hand = await _store.read(_handKey);
      // The person was faster.
      if (_isChanged || _isDisposed) return;
      _display = ThemeMode.values.asNameMap()[display] ?? _display;
      _isLeftHanded = hand == _left;
      notifyListeners();
    } on Object {
      return;
    }
  }

  Future<void> showAs(ThemeMode display) {
    _display = display;
    return _keep(_displayKey, display.name);
  }

  Future<void> useHand({required bool isLeft}) {
    _isLeftHanded = isLeft;
    return _keep(_handKey, isLeft ? _left : _right);
  }

  Future<void> _keep(String key, String value) async {
    _isChanged = true;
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

import 'package:flutter/services.dart';

import 'device_reading.dart';

export 'device_reading.dart';

/// The only place where the app talks to Android about the phone itself.
class RescueDevice {
  const RescueDevice();

  static const _channel = MethodChannel('org.rescuemesh.device');

  /// Never throws. What cannot be read stays null.
  Future<DeviceReading> read() async {
    final Map<String, Object?>? values;
    try {
      values = await _channel.invokeMapMethod<String, Object?>('read');
    } on PlatformException {
      return const DeviceReading();
    } on MissingPluginException {
      return const DeviceReading();
    }
    if (values == null) return const DeviceReading();
    return DeviceReading(
      freeBytes: values['freeBytes'] as int?,
      batteryPercent: values['batteryPercent'] as int?,
      isCharging: values['isCharging'] as bool?,
      internet: InternetAccess.values.asNameMap()[values['internet']],
      canRecordSound: values['canRecordSound'] as bool?,
      appVersion: values['appVersion'] as String?,
      systemVersion: values['systemVersion'] as String?,
      model: values['model'] as String?,
    );
  }

  /// Returns false when this phone has no such page.
  Future<bool> openSettings(SettingsPage page) =>
      _open('openSettings', page.name);

  /// Shows [number] in the phone app. The person makes the call. Returns false
  /// when this phone has no phone app.
  Future<bool> openDialer(String number) => _open('openDialer', number);

  /// Turns off the sound and vibration of presses in this app, and makes the
  /// screen dark. Other apps and calls can still make a sound.
  Future<bool> setSilent({required bool isSilent}) =>
      _open('setSilent', isSilent);

  /// Lets the person choose an app for [text]. Returns false when there is none.
  Future<bool> shareText(String text) => _open('shareText', text);

  Future<bool> _open(String method, Object argument) async {
    try {
      return await _channel.invokeMethod<bool>(method, argument) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

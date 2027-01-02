import 'package:flutter/services.dart';

import 'device_reading.dart';

export 'device_reading.dart';

/// The only place where the app talks to Android about the phone itself.
class RescueDevice implements PositionReader {
  const RescueDevice();

  static const _channel = MethodChannel('org.rescuemesh.device');
  static const _internet = EventChannel('org.rescuemesh.device/internet');
  static const _compass = EventChannel('org.rescuemesh.device/compass');
  static const _links = EventChannel('org.rescuemesh.device/links');
  static const _positions = EventChannel('org.rescuemesh.device/positions');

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
      isMetered: values['isMetered'] as bool?,
      canRecordSound: values['canRecordSound'] as bool?,
      position: _access(values['position']),
      appVersion: values['appVersion'] as String?,
      systemVersion: values['systemVersion'] as String?,
      model: values['model'] as String?,
    );
  }

  /// Fires when a network comes or goes, or begins to reach the internet.
  Stream<void> get internetChanges => _internet.receiveBroadcastStream();

  /// Where the top of the screen points. It uses the battery while somebody
  /// listens, and ends at once on a phone without a compass.
  ///
  /// The needle does not point to north everywhere, so it has to know about where
  /// the phone is. That stays on the phone.
  Stream<Heading> headingAt({
    required double latitude,
    required double longitude,
  }) => _compass
      .receiveBroadcastStream([latitude, longitude])
      .map(
        (event) => switch (event) {
          {'degrees': final double degrees, 'isExact': final bool isExact} => (
            degrees: degrees,
            isExact: isExact,
          ),
          _ => throw FormatException('Not a heading', event),
        },
      );

  @override
  Future<PositionAccess> positionAccess() => _positionAccess('positionAccess');

  @override
  Future<PositionAccess> askForPosition() => _positionAccess('askForPosition');

  Future<PositionAccess> _positionAccess(String method) async {
    try {
      return _access(await _channel.invokeMethod<String>(method)) ??
          PositionAccess.missing;
    } on PlatformException {
      return PositionAccess.missing;
    } on MissingPluginException {
      return PositionAccess.missing;
    }
  }

  static PositionAccess? _access(Object? name) =>
      PositionAccess.values.asNameMap()[name];

  @override
  Future<List<MeasuredPosition>> lastPositions() async {
    try {
      final known = await _channel.invokeListMethod<Object?>('lastPositions');
      return [...?known?.map(_measured)];
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Stream<MeasuredPosition> get positions =>
      _positions.receiveBroadcastStream().map(_measured);

  static MeasuredPosition _measured(Object? event) => switch (event) {
    {
      'latitude': final double latitude,
      'longitude': final double longitude,
      'accuracyMeters': final double accuracyMeters,
      'ageMilliseconds': final int age,
      'isSatellite': final bool isSatellite,
    } =>
      (
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: accuracyMeters,
        age: Duration(milliseconds: age),
        isSatellite: isSatellite,
      ),
    _ => throw FormatException('Not a position', event),
  };

  /// The `geo:` links with which another app opened this one. Only one can listen.
  Stream<String> get placeLinks => _links.receiveBroadcastStream().cast();

  /// Replaces the last plan. With null, Android does not start the app.
  Future<void> planWork(PlannedWork? plan) =>
      _open('planWork', plan == null ? null : _toMap(plan));

  /// Does the planned [work] when its time has come. Its answer is the next
  /// plan. [onStop] asks to end it soon, because Android or the person needs the
  /// phone. [hasScreen] is false when Android started the app only for this.
  Future<void> takeWork(
    Future<PlannedWork?> Function(int failures) work, {
    required void Function() onStop,
    required bool hasScreen,
  }) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'work':
          final plan = await work(call.arguments as int);
          return plan == null ? null : _toMap(plan);
        case 'stopWork':
          onStop();
      }
      return null;
    });
    await _open('takeWork', hasScreen);
  }

  /// Ends what runs without a screen, so that only one of the two has the
  /// storage open. Waits for that, but not for long, because an SOS may wait.
  Future<void> endWorkWithoutScreen() => _open('endWorkWithoutScreen', null);

  static Map<String, Object> _toMap(PlannedWork plan) => {
    'afterMilliseconds': plan.after.inMilliseconds,
    'isUrgent': plan.isUrgent,
    'failures': plan.failures,
  };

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

  Future<bool> _open(String method, Object? argument) async {
    try {
      return await _channel.invokeMethod<bool>(method, argument) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

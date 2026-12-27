/// Whether this phone can reach the internet.
enum InternetAccess {
  /// No network.
  none,

  /// There is a network, but the system could not reach the internet over it.
  unconfirmed,

  /// The system reached the internet over it.
  working,
}

/// A page of the phone settings.
enum SettingsPage { internet, storage, batterySaver, app }

/// What the system says about this phone. Null means that it is not known.
class DeviceReading {
  const DeviceReading({
    this.freeBytes,
    this.batteryPercent,
    this.isCharging,
    this.internet,
    this.canRecordSound,
    this.appVersion,
    this.systemVersion,
    this.model,
  });

  /// Free space where the app stores its data.
  final int? freeBytes;
  final int? batteryPercent;
  final bool? isCharging;
  final InternetAccess? internet;
  final bool? canRecordSound;
  final String? appVersion;
  final String? systemVersion;

  /// The product name of the phone, not a name that its owner gave it.
  final String? model;
}

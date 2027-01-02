/// Whether this phone can reach the internet.
enum InternetAccess {
  /// No network.
  none,

  /// There is a network, but the system could not reach the internet over it.
  unconfirmed,

  /// The system reached the internet over it.
  working,
}

/// Where the top of the screen points, in degrees from north over east. When it is
/// not [isExact], metal or a magnet may be near.
typedef Heading = ({double degrees, bool isExact});

/// A page of the phone settings.
enum SettingsPage { internet, storage, batterySaver, app }

/// When Android starts the app without a screen. There has to be internet too.
/// [after] is the shortest time until then. An urgent one is not put off while
/// the phone lies still. [failures] comes back with the work.
typedef PlannedWork = ({Duration after, bool isUrgent, int failures});

/// What the system says about this phone. Null means that it is not known.
class DeviceReading {
  const DeviceReading({
    this.freeBytes,
    this.batteryPercent,
    this.isCharging,
    this.internet,
    this.isMetered,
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

  /// Whether every byte may cost money, as with mobile data.
  final bool? isMetered;
  final bool? canRecordSound;
  final String? appVersion;
  final String? systemVersion;

  /// The product name of the phone, not a name that its owner gave it.
  final String? model;
}

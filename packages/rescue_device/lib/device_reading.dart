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

/// Whether the app can find out where this phone is.
enum PositionAccess {
  ready,

  /// Android gives this app only a position that is about 2 km exact.
  onlyRoughly,

  /// Android has to ask the person first.
  needsPermission,

  /// Android will not ask again. Only its settings can change that.
  blocked,

  /// It is off for the whole phone.
  off,

  /// This phone has nothing that measures it.
  missing,
}

/// What Android says about where the phone was. [age] does not depend on the
/// clock of the phone, which can be wrong. Without [isSatellite], it comes from
/// the networks around the phone, or from a mix.
typedef MeasuredPosition = ({
  double latitude,
  double longitude,
  double accuracyMeters,
  Duration age,
  bool isSatellite,
});

/// Finds out where the phone is, and only while somebody asks.
abstract interface class PositionReader {
  Future<PositionAccess> positionAccess();

  /// Lets Android ask the person when that is needed.
  Future<PositionAccess> askForPosition();

  /// What the phone knows already. It does not measure for it.
  Future<List<MeasuredPosition>> lastPositions();

  /// Measures while somebody listens, and only while the app is on the screen. It
  /// ends at once when the app may not.
  Stream<MeasuredPosition> get positions;
}

/// A page of the phone settings.
enum SettingsPage { internet, storage, batterySaver, position, app }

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
    this.position,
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
  final PositionAccess? position;
  final String? appVersion;
  final String? systemVersion;

  /// The product name of the phone, not a name that its owner gave it.
  final String? model;
}

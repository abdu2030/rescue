import 'dart:typed_data';

/// What this phone still needs before it can reach phones nearby.
enum TransportState {
  /// Nothing.
  ready,

  /// The person has not allowed it. The app can ask.
  needsPermission,

  /// Android does not ask any more. Only the settings of the app help.
  permissionBlocked,
  bluetoothOff,

  /// This phone lacks a part that the transport is built on, or it is switched
  /// off or too old.
  missingService,
}

class TransportReading {
  const TransportReading({required this.state, this.asksForLocation = false});

  final TransportState state;

  /// Up to Android 12, Android calls this permission "location".
  final bool asksForLocation;
}

class SearchSettings {
  const SearchSettings({
    required this.network,
    required this.name,
    required this.isLowPower,
  });

  /// Only phones with the same network find each other.
  final String network;

  /// Every phone nearby can read it before anybody proved who they are, so it
  /// must be random and say nothing about this phone.
  final String name;

  /// Uses only radios that need little battery. They reach less far.
  final bool isLowPower;
}

/// What Android shows while the app works in the background.
class BackgroundNotice {
  const BackgroundNotice({
    required this.channel,
    required this.title,
    required this.text,
  });

  /// The name of this kind of notice in the settings of the phone.
  final String channel;
  final String title;
  final String text;
}

sealed class TransportEvent {
  const TransportEvent();
}

/// Something outside the app changed, such as Bluetooth. A new
/// [MeshTransport.read] tells what.
class TransportChanged extends TransportEvent {
  const TransportChanged();
}

/// Something happened with another phone.
sealed class PeerEvent extends TransportEvent {
  const PeerEvent(this.peer);

  /// Where the other phone can be reached. It says nothing about who that is, and
  /// one phone can have several: one where it was found, and another one when it
  /// asks. Its name tells that they belong together.
  final String peer;
}

class PeerFound extends PeerEvent {
  const PeerFound(super.peer, {required this.name});

  /// The random name from its [SearchSettings].
  final String name;
}

/// The other phone cannot be found any more. A connection to it may still work.
class PeerLost extends PeerEvent {
  const PeerLost(super.peer);
}

/// Both phones must accept before they are connected.
class PeerAsks extends PeerEvent {
  const PeerAsks(super.peer, {required this.name});

  /// The random name from its [SearchSettings].
  final String name;
}

class PeerConnected extends PeerEvent {
  const PeerConnected(super.peer);
}

/// They were not connected yet, and will not be.
class ConnectionFailed extends PeerEvent {
  const ConnectionFailed(super.peer);
}

/// The connection ended, because the other phone closed it or is out of reach.
class PeerLeft extends PeerEvent {
  const PeerLeft(super.peer);
}

/// The other phone sent something. The first messages may come from anybody.
class PeerWrote extends PeerEvent {
  const PeerWrote(super.peer, this.data);

  final Uint8List data;
}

/// A way to reach phones nearby without internet.
///
/// The app knows only this contract. So another radio can replace the first one,
/// for example on phones without Google Play services.
///
/// A connection proves nothing about the other phone. What it is allowed to get
/// must be decided above this contract.
abstract interface class MeshTransport {
  Stream<TransportEvent> get events;

  /// Never throws. Null when it is not known.
  Future<TransportReading?> read();

  /// Shows the question of Android, and returns what is true after it.
  Future<TransportReading?> askPermission();

  /// Shows the question of Android. Returns false when this phone has no such
  /// question. [TransportChanged] follows when Bluetooth is on.
  Future<bool> askForBluetooth();

  /// Looks for other phones, and lets them find this one. Ends an earlier search
  /// and its connections. Returns the number that the transport gives a problem,
  /// or null when the search runs.
  Future<int?> startSearch(SearchSettings settings);

  /// Also closes every connection.
  Future<void> stopSearch();

  /// Asks a phone that was found. [PeerAsks] or [ConnectionFailed] follows.
  Future<void> connect(String peer);

  Future<void> accept(String peer);

  Future<void> reject(String peer);

  /// Sends [data] of up to 32 KB to a connected phone. It arrives complete and
  /// in order, or [PeerLeft] follows.
  Future<void> send(String peer, Uint8List data);

  /// Also stops an attempt to connect. No event follows.
  Future<void> disconnect(String peer);

  /// Lets the app work while nobody looks at it, and ends that with null. Must
  /// begin while the app is visible. Returns false when Android refuses.
  Future<bool> keepWorking(BackgroundNotice? notice);
}

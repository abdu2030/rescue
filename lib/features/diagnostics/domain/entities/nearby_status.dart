import 'package:rescue_mesh_transport/mesh_transport.dart';

/// How the search for phones nearby is doing. It has no field for anything about
/// another phone.
typedef NearbyStatus = ({
  /// Null when the phone does not say.
  TransportState? state,

  /// False when the person switched the search off.
  bool isOn,

  /// Null while this phone does not look for others.
  int? connected,

  /// The number of the problem that keeps the search from starting.
  int? problem,
});

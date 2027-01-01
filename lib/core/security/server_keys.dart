import '../protocol/compact_form.dart';

/// Other servers that the built-in one named, and when it did.
typedef NamedServers = ({Set<String> ids, DateTime at});

/// The servers that this phone believes. One is built into the app, and only it
/// can name others. See "Another Server Key" in
/// `docs/protocol/public-records-v1.md`.
class ServerKeys {
  ServerKeys(this.builtIn, [this._named]);

  static const _mostNamed = 4;

  final String builtIn;
  NamedServers? _named;

  /// Null is the signer of something with a wrong signature.
  bool believes(String? deviceId) =>
      deviceId != null &&
      (deviceId == builtIn || (_named?.ids.contains(deviceId) ?? false));

  /// An older word never takes the place of a newer one. Otherwise somebody with
  /// a stolen key could bring back the time when it still counted.
  bool isNews(NamedServers named) => !(_named?.at.isAfter(named.at) ?? false);

  void learn(NamedServers named) {
    if (isNews(named)) _named = named;
  }

  /// What they would be after [named], without changing them.
  ServerKeys after(NamedServers? named) =>
      ServerKeys(builtIn, named != null && isNews(named) ? named : _named);

  /// Null when [message] does not name servers as it should. Whether it may do so
  /// is not checked here.
  static NamedServers? namedIn(SignedMessage message) =>
      switch (message.payload) {
        {'serverIds': final List<Object?> ids}
            when (message.payload as Map).length == 1 &&
                ids.length <= _mostNamed &&
                ids.toSet().length == ids.length &&
                ids.every((id) => id is String && _deviceId.hasMatch(id)) =>
          (ids: {...ids.cast<String>()}, at: message.envelope.createdAt),
        _ => null,
      };

  static final _deviceId = RegExp(r'^dev_[0-9a-f]{24}$');
}

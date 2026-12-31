import 'dart:convert';

import '../device/supply_level.dart';
import 'attached_file.dart';
import 'canonical_json.dart';
import 'compact_form.dart';
import 'message_envelope.dart';

/// What a phone tells another one, after both proved which device they are.
///
/// It is only a claim. It helps to decide what is worth sending, and never
/// proves that something was taken. Battery and space are rough, because an
/// exact number would help to follow a phone.
class PhoneCapabilities {
  const PhoneCapabilities({
    required this.messageVersions,
    required this.takes,
    required this.maxMessageBytes,
    required this.maxChunkBytes,
    this.battery,
    this.space,
  });

  /// What this version of the app can do. A phone must not say that it [takes]
  /// more than it stores, or others would send it for nothing.
  const PhoneCapabilities.ofThisVersion({
    this.takes = const {},
    this.battery,
    this.space,
  }) : messageVersions = const {envelopeSchemaVersion},
       maxMessageBytes = maxTextEnvelopeBytes,
       maxChunkBytes = AttachedFile.pieceBytes;

  /// Reads the text of another phone. Throws a [FormatException] when it is not
  /// what this version expects. Fields that it does not know are ignored.
  factory PhoneCapabilities.decode(List<int> text) {
    if (text.length > maxBytes) throw const FormatException('Too long.');
    final json = jsonDecode(utf8.decode(text));
    if (json is! Map<String, Object?> || json['type'] != type) {
      throw const FormatException('No capabilities.');
    }
    return PhoneCapabilities(
      messageVersions: _names(json['messageVersions']),
      takes: _names(json['takes']),
      // Every phone must be able to take an SOS.
      maxMessageBytes: _size(json['maxMessageBytes'], least: maxCompactBytes),
      maxChunkBytes: _size(json['maxChunkBytes'], least: 0),
      battery: _level(json['battery']),
      space: _level(json['space']),
    );
  }

  static const type = 'session.capabilities.v1';

  /// More than any real phone needs. Checked before the text is read.
  static const maxBytes = 2048;
  static const _maxNames = 32;
  static final _name = RegExp(r'^[a-z][A-Za-z0-9.-]{0,55}\.v\d+(\.\d+)?$');

  /// The versions of the message envelope that the phone reads.
  final Set<String> messageVersions;

  /// The kinds of messages that the phone takes over, see [PayloadType].
  final Set<String> takes;

  /// The largest message with its payload, unpacked.
  final int maxMessageBytes;

  /// The largest piece of a photo or video. 0 means that it takes none.
  final int maxChunkBytes;

  /// Null when the phone does not say.
  final SupplyLevel? battery;
  final SupplyLevel? space;

  /// Whether two phones have a message version in common.
  bool understands(PhoneCapabilities other) =>
      messageVersions.intersection(other.messageVersions).isNotEmpty;

  List<int> encode() => utf8.encode(canonicalizeJson(toJson()));

  Map<String, Object?> toJson() => {
    'type': type,
    'messageVersions': messageVersions.toList()..sort(),
    'takes': takes.toList()..sort(),
    'maxMessageBytes': maxMessageBytes,
    'maxChunkBytes': maxChunkBytes,
    'battery': ?battery?.name,
    'space': ?space?.name,
  };

  static Set<String> _names(Object? value) {
    if (value is! List<Object?> || value.length > _maxNames) {
      throw const FormatException('No list of names.');
    }
    return {
      for (final name in value)
        if (name is String && _name.hasMatch(name))
          name
        else
          throw const FormatException('No name.'),
    };
  }

  static int _size(Object? value, {required int least}) {
    if (value is int && value >= least && value <= maxCanonicalInteger) {
      return value;
    }
    throw const FormatException('No size.');
  }

  /// A later version may have more levels. Then this one does not know it.
  static SupplyLevel? _level(Object? value) =>
      SupplyLevel.values.asNameMap()[value];
}

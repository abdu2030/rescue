import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'canonical_json.dart';
import 'compact_form.dart';

/// What two phones say to find out which messages and files one of them is
/// missing, and whether a message arrived. The messages themselves travel in
/// between in the compact form, and the files as [FilePart]s.
///
/// `docs/protocol/peer-session-v1.md` describes the order. Everything here is
/// only a claim of the other phone.
sealed class InventoryMessage {
  const InventoryMessage();

  /// Reads the text of a proven phone. Null when it is about something that this
  /// version does not know. Throws a [FormatException] when no phone would say
  /// it.
  static InventoryMessage? decode(List<int> text) {
    if (text.length > maxBytes) throw const FormatException('Too long.');
    final json = jsonDecode(utf8.decode(text));
    if (json is! Map<String, Object?> || json['type'] is! String) {
      throw const FormatException('No message.');
    }
    return switch (json['type']) {
      OfferMessage.type => OfferMessage(
        count: _number(json['count'], least: 1),
        digest: _match(_digest, json['digest']),
        first: switch (json['first']) {
          null => const [],
          final first => _ids(first, least: 1),
        },
      ),
      ShowMessage.type => ShowMessage(
        _number(json['from'], least: 0),
        parts: switch (json['parts']) {
          null => null,
          final parts => _match(_parts, parts),
        },
      ),
      ListMessage.type => ListMessage(
        from: _number(json['from'], least: 0),
        to: _number(json['to'], least: 1),
        ids: _ids(json['ids'], least: 0),
      ),
      AskMessage.type => AskMessage(_ids(json['ids'], least: 1)),
      SkipMessage.type => SkipMessage(_ids(json['ids'], least: 1)),
      AnswerMessage.type when json['id'] == null && json['here'] == false =>
        const AnswerMessage.unreadable(),
      AnswerMessage.type => AnswerMessage(
        _match(_id, json['id']),
        isHere: json['here'] is bool
            ? json['here']! as bool
            : throw const FormatException('No answer.'),
        receipt: switch (json['receipt']) {
          null => null,
          final receipt => base64Url.decode(
            base64Url.normalize(_match(_packed, receipt)),
          ),
        },
      ),
      FilesMessage.type => FilesMessage(_pieces(json['pieces'])),
      FetchMessage.type => FetchMessage(
        _match(_id, json['id']),
        from: _number(json['from'], least: 0),
        length: _number(json['length'], least: 1),
      ),
      WaitMessage.type => WaitMessage(_match(_id, json['id'])),
      _ => null,
    };
  }

  /// Enough for [mostIds]. Checked before the text is read.
  static const maxBytes = 2048;

  /// In one message. Two phones measured about 2 KB in a second, and a new SOS
  /// must not wait long behind a list.
  static const mostIds = 100;

  static final _id = RegExp(r'^[A-Za-z0-9_-]{8}$');
  static final _digest = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static final _parts = RegExp(r'^[A-Za-z0-9_-]{256}$');
  static final _packed = RegExp(r'^[A-Za-z0-9_-]+$');

  Map<String, Object?> toJson();

  List<int> encode() => utf8.encode(canonicalizeJson(toJson()));

  static int _number(Object? value, {required int least}) {
    if (value is int && value >= least && value <= maxCanonicalInteger) {
      return value;
    }
    throw const FormatException('No number.');
  }

  static String _match(RegExp form, Object? value) {
    if (value is String && form.hasMatch(value)) return value;
    throw const FormatException('No id.');
  }

  static Map<String, int> _pieces(Object? value) {
    if (value is Map<String, Object?> &&
        value.isNotEmpty &&
        value.length <= mostIds) {
      return {
        for (final MapEntry(:key, :value) in value.entries)
          _match(_id, key): _number(value, least: 0),
      };
    }
    throw const FormatException('No list of files.');
  }

  static List<String> _ids(Object? value, {required int least}) {
    if (value is List<Object?> &&
        value.length >= least &&
        value.length <= mostIds) {
      final ids = {for (final id in value) _match(_id, id)};
      if (ids.length == value.length) return ids.toList();
    }
    throw const FormatException('No list of ids.');
  }
}

/// "I can give you [count] messages." It is said again when there are more. The
/// earlier ones keep their place.
class OfferMessage extends InventoryMessage {
  const OfferMessage({
    required this.count,
    required this.digest,
    this.first = const [],
  });

  static const type = 'session.offer.v1';

  final int count;

  /// See [digestOfIds]. Two phones with the same messages need no list.
  final String digest;

  /// The critical ones among the messages that are new in the list, or some of
  /// them. The other phone may ask for them at once, before it has seen the
  /// list.
  final List<String> first;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'count': count,
    'digest': digest,
    if (first.isNotEmpty) 'first': first,
  };
}

/// "Show me your list from this place on."
class ShowMessage extends InventoryMessage {
  const ShowMessage(this.from, {this.parts});

  static const type = 'session.show.v1';

  final int from;

  /// See [partsOfIds]. "And leave out where yours are the same." It counts for
  /// the rest of the conversation.
  final String? parts;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'from': from,
    'parts': ?parts,
  };
}

/// The list between two places, the most important message first.
class ListMessage extends InventoryMessage {
  const ListMessage({required this.from, required this.to, required this.ids});

  static const type = 'session.list.v1';

  final int from;

  /// The place where the rest of the list begins.
  final int to;

  /// Without those that the other phone has for sure.
  final List<String> ids;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'from': from,
    'to': to,
    'ids': ids,
  };
}

/// "I do not have these. Please give them to me."
class AskMessage extends InventoryMessage {
  const AskMessage(this.ids);

  static const type = 'session.ask.v1';

  final List<String> ids;

  @override
  Map<String, Object?> toJson() => {'type': type, 'ids': ids};
}

/// "I got these from another phone. You need not give them to me any more."
class SkipMessage extends InventoryMessage {
  const SkipMessage(this.ids);

  static const type = 'session.skip.v1';

  final List<String> ids;

  @override
  Map<String, Object?> toJson() => {'type': type, 'ids': ids};
}

/// "You gave me this one, and it is here now." Or it is not, and the phone does
/// not say why, because that would help somebody who tries things out.
class AnswerMessage extends InventoryMessage {
  const AnswerMessage(String this.id, {required this.isHere, this.receipt});

  /// "I cannot even read which message that is."
  const AnswerMessage.unreadable() : id = null, isHere = false, receipt = null;

  static const type = 'session.answer.v1';

  /// Null when the message could not be read. Only one is on its way at a time.
  final String? id;
  final bool isHere;

  /// The signed receipt in the compact form. Without it, nobody else would
  /// believe the answer. A receipt does not get one.
  final List<int>? receipt;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'id': ?id,
    'here': isHere,
    if (receipt case final receipt?)
      'receipt': base64Url.encode(receipt).replaceAll('=', ''),
  };
}

/// "I have so many pieces of these files, from the first one on." A later number
/// replaces an earlier one.
class FilesMessage extends InventoryMessage {
  const FilesMessage(this.pieces);

  static const type = 'session.files.v1';

  /// By the id of the message that describes the file.
  final Map<String, int> pieces;

  @override
  Map<String, Object?> toJson() => {'type': type, 'pieces': pieces};
}

/// "Give me this part of the file." It is inside of one piece.
class FetchMessage extends InventoryMessage {
  const FetchMessage(this.id, {required this.from, required this.length});

  static const type = 'session.fetch.v1';

  final String id;

  /// The first byte.
  final int from;
  final int length;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'id': id,
    'from': from,
    'length': length,
  };
}

/// "You cannot get this file from me now." A new [FilesMessage] tells when that
/// is over.
class WaitMessage extends InventoryMessage {
  const WaitMessage(this.id);

  static const type = 'session.wait.v1';

  final String id;

  @override
  Map<String, Object?> toJson() => {'type': type, 'id': id};
}

/// The answer to a [FetchMessage]: one byte that tells what it is, the id, the
/// place in the file, and the locked data.
class FilePart {
  const FilePart({required this.id, required this.from, required this.data});

  /// Throws a [FormatException] when no phone would say it.
  factory FilePart.decode(Uint8List text) {
    if (text.length <= _head || text.first != start) {
      throw const FormatException('No part of a file.');
    }
    return FilePart(
      id: base64Url.encode(Uint8List.sublistView(text, 1, 7)),
      from: ByteData.sublistView(text).getUint32(7),
      data: Uint8List.sublistView(text, _head),
    );
  }

  /// Neither JSON nor a message in the compact form begins with it.
  static const start = 0x70;
  static const _head = 11;

  /// As large as a message may be, so that a phone needs no more memory.
  static const mostBytes = maxTextEnvelopeBytes;

  final String id;
  final int from;
  final Uint8List data;

  Uint8List encode() {
    final text = Uint8List(_head + data.length)
      ..[0] = start
      ..setAll(1, base64Url.decode(id))
      ..setAll(_head, data);
    ByteData.sublistView(text).setUint32(7, from);
    return text;
  }
}

/// Stands for one message during one conversation. 48 bits.
///
/// - The key of the sender is in it, so nobody can hide a message by using its
///   number for another one.
/// - The [fingerprint] of the conversation is in it. So a list is worth nothing
///   later, two messages cannot be made to look the same in advance, and the id
///   can be short.
String shortIdOf({
  required List<int> fingerprint,
  required String keyId,
  required String messageId,
}) => base64Url.encode(
  sha256
      .convert([
        ...utf8.encode('rescuemesh-inventory-v1:'),
        ...fingerprint,
        ...utf8.encode(canonicalizeJson([keyId, messageId])),
      ])
      .bytes
      .sublist(0, 6),
);

/// The same for the same [ids] in every order.
String digestOfIds(Iterable<String> ids) => base64Url
    .encode(
      sha256
          .convert(utf8.encode((ids.toList()..sort()).join()))
          .bytes
          .sublist(0, 16),
    )
    .substring(0, 22);

const _letters =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/// Four letters for each part of a list. The first letter of an id tells its
/// part, so there are 64. Two phones that differ in a few messages differ in a
/// few parts, and need to compare only these.
String partsOfIds(Iterable<String> ids) {
  final parts = {for (final letter in _letters.split('')) letter: <String>[]};
  for (final id in ids) {
    parts[id[0]]!.add(id);
  }
  return [
    for (final part in parts.values)
      base64Url.encode(
        sha256.convert(utf8.encode((part..sort()).join())).bytes.sublist(0, 3),
      ),
  ].join();
}

/// Whether two phones have the same messages in the part of [id].
bool hasSamePart(String id, String parts, String? otherParts) {
  if (otherParts == null) return false;
  final start = _letters.indexOf(id[0]) * 4;
  return parts.substring(start, start + 4) ==
      otherParts.substring(start, start + 4);
}

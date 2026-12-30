import 'dart:convert';

/// Largest whole number that every JSON reader represents exactly.
const maxCanonicalInteger = 9007199254740991;

/// Writes [value] as `json-c14n-v1`: sorted keys, no spaces, whole numbers only.
///
/// Signatures and hashes cover this text, so every phone and the server must
/// produce exactly the same bytes for the same content.
String canonicalizeJson(Object? value) {
  return switch (value) {
    null => 'null',
    bool() || String() => jsonEncode(value),
    int() when value.abs() <= maxCanonicalInteger => '$value',
    List<Object?>() => '[${value.map(canonicalizeJson).join(',')}]',
    Map<String, Object?>() => _canonicalizeMap(value),
    _ => throw ArgumentError.value(
      value,
      'value',
      'Only null, booleans, strings, whole numbers, lists, and maps with text keys can be signed',
    ),
  };
}

/// Without the empty places at the end, as the protocol writes it.
String base64UrlOf(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

String _canonicalizeMap(Map<String, Object?> map) {
  final keys = map.keys.toList()..sort();
  final fields = keys.map(
    (key) => '${jsonEncode(key)}:${canonicalizeJson(map[key])}',
  );
  return '{${fields.join(',')}}';
}

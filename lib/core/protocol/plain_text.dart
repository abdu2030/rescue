/// Signs that nobody sees, such as those that turn the direction of a text.
final _hidden = RegExp(r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]', unicode: true);

/// One line without hidden signs, so that a text shows what it is.
bool isPlainLine(Object? value, {required int most}) =>
    _isPlain(value, most) && !_hidden.hasMatch(value! as String);

/// As [isPlainLine], with several lines.
bool isPlainText(Object? value, {required int most}) =>
    _isPlain(value, most) &&
    !_hidden.hasMatch((value! as String).replaceAll('\n', ''));

bool _isPlain(Object? value, int most) =>
    value is String &&
    value.isNotEmpty &&
    value.length <= most &&
    value.trim() == value;

/// What somebody typed, as [isPlainText] wants it.
String plainText(String typed) => typed
    .replaceAll('\t', ' ')
    .split('\n')
    .map((line) => line.replaceAll(_hidden, ''))
    .join('\n')
    .trim();

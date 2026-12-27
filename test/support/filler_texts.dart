import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:rescue/l10n/texts.dart';

/// Stands in for a translation in pictures, until a person has written one.
///
/// It says nothing. The words are Ethiopic letters without meaning, and 40 %
/// longer on the screen than the English words. So the pictures show whether the
/// font has the letters, and whether a longer language fits.
class FillerTexts implements RescueLocalizations {
  FillerTexts._();

  static const LocalizationsDelegate<RescueLocalizations> delegate =
      _FillerDelegate();

  static final Map<String, Object?> _english =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, Object?>;

  @override
  String get localeName => 'am';

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = _nameOf(invocation.memberName);
    final text = _english[key];
    if (text is! String) return super.noSuchMethod(invocation);

    final about = _english['@$key'] as Map<String, Object?>?;
    final names = (about?['placeholders'] as Map<String, Object?>?)?.keys;
    return _filled(text, {
      for (final (i, name) in (names ?? const <String>[]).indexed)
        name: '${invocation.positionalArguments[i]}',
    });
  }

  static String _nameOf(Symbol symbol) =>
      '$symbol'.replaceFirst('Symbol("', '').replaceFirst('")', '');

  /// Replaces the placeholders, and keeps what they stand for as it is.
  static String _filled(String text, Map<String, String> values) {
    final result = StringBuffer();
    var i = 0;
    while (i < text.length) {
      final open = text.indexOf('{', i);
      if (open < 0) {
        result.write(_ethiopic(text.substring(i)));
        break;
      }
      result.write(_ethiopic(text.substring(i, open)));
      final close = _closing(text, open);
      final [name, ...rest] = text.substring(open + 1, close).split(', ');
      result.write(
        rest.isEmpty
            ? values[name]
            : _filled(_branch(rest.skip(1).join(', '), values[name]!), values),
      );
      i = close + 1;
    }
    return '$result';
  }

  /// The text for [value] in "fire{Fire} other{Something else}".
  static String _branch(String branches, String value) {
    final found = <String, String>{};
    for (final match in RegExp(r'(=?\w+)\{').allMatches(branches)) {
      final close = _closing(branches, match.end - 1);
      found[match[1]!] = branches.substring(match.end, close);
    }
    return found[value] ?? found['=$value'] ?? found['other']!;
  }

  static int _closing(String text, int open) {
    var depth = 0;
    for (var i = open; i < text.length; i++) {
      if (text[i] == '{') depth++;
      if (text[i] == '}' && --depth == 0) return i;
    }
    throw FormatException('No closing bracket', text, open);
  }

  static const _letters = 'ሀለመሰረሸቀበተነአከወዘየደገጠፈሁሉሙሱሩ';

  /// Ethiopic letters are wider than Latin ones, so few more are needed.
  static const _moreLetters = 1.07;

  static String _ethiopic(String text) => text
      .replaceAllMapped(RegExp('[A-Za-z]+'), (match) {
        final word = match[0]!;
        return String.fromCharCodes([
          for (var i = 0; i < (word.length * _moreLetters).round(); i++)
            _letters.codeUnitAt(
              (word.codeUnitAt(i % word.length) + i) % _letters.length,
            ),
        ]);
      })
      .replaceAll('.', '።')
      .replaceAll(',', '፣');
}

class _FillerDelegate extends LocalizationsDelegate<RescueLocalizations> {
  const _FillerDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<RescueLocalizations> load(Locale locale) =>
      SynchronousFuture(FillerTexts._());

  @override
  bool shouldReload(_FillerDelegate old) => false;
}

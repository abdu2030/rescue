import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rules for the files in lib/l10n, see docs/design/design-system.md.
void main() {
  Map<String, Object?> read(File file) =>
      jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  Iterable<String> keysOf(Map<String, Object?> texts) =>
      texts.keys.where((key) => !key.startsWith('@'));

  final files = Directory('lib/l10n')
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.arb'))
      .toList();
  final english = read(files.singleWhere((f) => f.path.endsWith('app_en.arb')));

  test('every text is explained to translators and used in the app', () {
    final code = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // Not the generated files, which name every text.
        .where((f) => !f.path.contains('rescue_localizations'))
        .map((file) => file.readAsStringSync())
        .join();
    final used = {
      for (final match in RegExp(r'\btexts\s*\.(\w+)').allMatches(code))
        match[1],
    };
    for (final key in keysOf(english)) {
      final about = english['@$key'] as Map<String, Object?>?;
      expect(about?['description'], isNotNull, reason: key);
      expect(used, contains(key));
    }
  });

  test('a language is complete, and a person approved every text', () {
    for (final file in files) {
      final texts = read(file);
      if (texts['@@locale'] == 'en') continue;
      expect(keysOf(texts).toSet(), keysOf(english).toSet());
      for (final key in keysOf(english)) {
        final about = texts['@$key'] as Map<String, Object?>?;
        expect(
          about?['x-approvedBy'],
          isA<String>().having((name) => name.trim(), 'name', isNotEmpty),
          reason: '${file.path}: $key',
        );
      }
    }
  });
}

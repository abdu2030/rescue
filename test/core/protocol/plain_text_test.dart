import 'package:flutter_test/flutter_test.dart';
import 'package:rescue/core/protocol/plain_text.dart';

void main() {
  test('what somebody typed becomes a plain text', () {
    for (final (typed, text) in [
      ('  Bole \n', 'Bole'),
      ('The bridge\r\nis closed', 'The bridge\nis closed'),
      ('Water\there', 'Water here'),
      ('Turned \u202eround\u200b', 'Turned round'),
      ('ቦሌ፣\n\nከወንዙ አጠገብ', 'ቦሌ፣\n\nከወንዙ አጠገብ'),
      (' \u200b\n ', ''),
    ]) {
      expect(plainText(typed), text);
      expect(isPlainText(plainText(typed), most: 100), text.isNotEmpty);
    }
  });

  test('a line is no text with several lines', () {
    expect(isPlainLine('One line', most: 8), isTrue);
    expect(isPlainLine('One line', most: 7), isFalse);
    expect(isPlainLine('Two\nlines', most: 100), isFalse);
    expect(isPlainText('Two\nlines', most: 100), isTrue);
    for (final value in [null, 1, '', ' a']) {
      expect(isPlainLine(value, most: 100), isFalse);
      expect(isPlainText(value, most: 100), isFalse);
    }
  });
}

import 'package:ajerni_app/src/core/l10n/localized_numbers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'codes retain zeroes and do not accept decimal punctuation as digits',
    () {
      expect(
        normalizeDigits(' \u0660\u06F0\u0662\u06F3\u0664\u0665 '),
        '002345',
      );
      expect(normalizeDigits('1\u066B2'), '1\u066B2');
    },
  );

  test('mixed localized money preserves exact fils', () {
    expect(
      normalizeDecimalInput('\u0663\u06F50\u066B\u0662\u06F5\u0661'),
      '350.251',
    );
  });
}

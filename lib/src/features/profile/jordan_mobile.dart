import 'package:flutter/services.dart';

import '../../core/l10n/localized_numbers.dart';

/// The ten local digits (`07XXXXXXXX`) of whatever was typed, pasted or stored:
/// Arabic digits, spaces, dashes and the `+962`, `00962` or `962` prefix are
/// all understood.
String _local(String raw) {
  final digits = normalizeDigits(raw).replaceAll(RegExp(r'\D'), '');
  final prefix = RegExp(r'^(?:00962|962)0?').firstMatch(digits);
  if (prefix != null) return '0${digits.substring(prefix.end)}';
  return digits.startsWith('7') ? '0$digits' : digits;
}

bool isJordanMobile(String raw) => RegExp(r'^07[789]\d{7}$').hasMatch(_local(raw));

/// `+9627XXXXXXXX`, the form the backend stores. Empty when there is no number.
String internationalMobile(String raw) {
  final local = _local(raw);
  return local.isEmpty ? '' : '+962${local.replaceFirst(RegExp('^0'), '')}';
}

/// `0791 234 567`, the way people write it.
String formatJordanMobile(String raw) {
  final local = _local(raw);
  return [
    for (final (from, to) in const [(0, 4), (4, 7), (7, 10)])
      if (local.length > from) local.substring(from, local.length < to ? local.length : to),
  ].join(' ');
}

/// Groups the number while it is typed and keeps the cursor on its digit.
class JordanMobileFormatter extends TextInputFormatter {
  const JordanMobileFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    // Still typing the country code: tidy up once a real digit follows it.
    final countryCode = RegExp(r'^(?:\+|\+?9(?:6(?:2)?)?|00(?:9(?:6(?:2)?)?)?)$');
    if (countryCode.hasMatch(normalizeDigits(newValue.text))) return newValue;
    final text = formatJordanMobile(newValue.text);
    final end = newValue.selection.end;
    if (end < 0 || end >= newValue.text.length) {
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    final digitsAfter = normalizeDigits(newValue.text.substring(end)).replaceAll(RegExp(r'\D'), '').length;
    var offset = text.length;
    for (var left = digitsAfter; left > 0 && offset > 0; offset--) {
      if (text[offset - 1] != ' ') left--;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

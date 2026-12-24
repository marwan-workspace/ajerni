/// Convert Arabic-Indic and Persian digits without interpreting the value.
/// Leading zeroes in verification codes must survive normalization.
String normalizeDigits(String value) => value.trim().replaceAllMapped(
  RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'),
  (match) => (match[0]!.codeUnitAt(0) & 15).toString(),
);

/// Normalize decimal punctuation without rounding or parsing through double.
String normalizeDecimalInput(String value) =>
    normalizeDigits(value).replaceAll('\u066B', '.');

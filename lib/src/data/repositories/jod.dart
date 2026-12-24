/// Parses JOD decimal text directly into integer fils. Sale prices and
/// discovery bounds allow twelve integral digits, monthly rent allows ten.
int? parseJodFils(String text, {bool allowSalePrice = false}) {
  final parts = _jod.firstMatch(text);
  if (parts == null || (!allowSalePrice && parts[1]!.length > 10)) return null;
  return int.parse(parts[1]!) * 1000 +
      int.parse((parts[2] ?? '').padRight(3, '0'));
}

final _jod = RegExp(r'^(0|[1-9]\d{0,11})(?:\.(\d{1,3}))?$');

/// JOD text as a number to show and compare: "350.000" is 350 and "350.250"
/// is 350.25. Null when it is not a valid monthly rent.
num? parseJod(String text) {
  final fils = parseJodFils(text);
  return fils == null ? null : jodFromFils(fils);
}

/// Whole dinars stay whole, so they read "350" and not "350.0".
num jodFromFils(int fils) => fils % 1000 == 0 ? fils ~/ 1000 : fils / 1000;

/// What [amount] is above [other], to the fils.
num jodDifference(num amount, num other) => jodFromFils((amount * 1000).round() - (other * 1000).round());

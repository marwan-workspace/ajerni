import 'package:flutter/services.dart' show FontLoader, rootBundle;

/// Tests measure text in a wide stand-in font unless the real ones are loaded.
Future<void> loadAppFonts() async {
  const files = {
    'DM Sans': ['dm_sans/DMSans-Variable.ttf'],
    'IBM Plex Sans Arabic': [
      'ibm_plex_sans_arabic/IBMPlexSansArabic-Regular.ttf',
      'ibm_plex_sans_arabic/IBMPlexSansArabic-Medium.ttf',
      'ibm_plex_sans_arabic/IBMPlexSansArabic-SemiBold.ttf',
      'ibm_plex_sans_arabic/IBMPlexSansArabic-Bold.ttf',
    ],
  };
  for (final MapEntry(key: family, value: paths) in files.entries) {
    final loader = FontLoader(family);
    for (final path in paths) {
      loader.addFont(rootBundle.load('assets/fonts/$path'));
    }
    await loader.load();
  }
}

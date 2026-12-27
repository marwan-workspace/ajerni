import 'package:flutter/material.dart';
import 'translations_ar.dart';
import 'translations_en.dart';

class AppLocalizations {
  final Locale locale;
  const AppLocalizations(this.locale);

  static const supportedLocales = [Locale('en'), Locale('ar')];

  static AppLocalizations of(BuildContext context) {
    final result = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(result != null, 'No AppLocalizations found in context');
    return result!;
  }

  /// A counted noun, such as "12 months". Arabic has separate forms for one,
  /// two, 3 to 10, and 11 or more.
  String count(String noun, int n) => t(
    '${noun}_${switch (n) {
      0 when _map.containsKey('${noun}_zero') => 'zero',
      1 => 'one',
      2 => 'two',
      _ => switch (n % 100) {
        >= 3 && <= 10 => 'few',
        _ => 'many',
      },
    }}',
    {'n': n},
  );

  Map<String, String> get _map => locale.languageCode == 'ar' ? arStrings : enStrings;

  /// Translate [key], substituting any `{param}` placeholders from [params].
  String t(String key, [Map<String, Object>? params]) {
    var value = _map[key] ?? enStrings[key] ?? key;
    if (params != null) {
      params.forEach((k, v) {
        value = value.replaceAll('{$k}', '$v');
      });
    }
    return value;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  String t(String key, [Map<String, Object>? params]) => l10n.t(key, params);
  bool get isAr => l10n.locale.languageCode == 'ar';
  String count(String noun, int n) => l10n.count(noun, n);
}

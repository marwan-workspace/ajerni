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

  Map<String, String> get _map => locale.languageCode == 'ar' ? arStrings : enStrings;

  String homesCount(int count) {
    if (count == 1) return t('homeSingle');
    if (locale.languageCode == 'ar') {
      if (count == 2) return t('homeDual');
      final last = count % 100;
      if (last >= 3 && last <= 10) return t('homeFew', {'n': count});
      if (last < 3) return t('homeTotal', {'n': count});
    }
    return t('homesCount', {'n': count});
  }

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
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/l10n/app_localizations.dart';
import 'core/l10n/locale_controller.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'data/repositories/connected_account_repository.dart';
import 'data/repositories/connected_api.dart';
import 'features/auth/connected_account_screen.dart';

class AjerniApp extends ConsumerStatefulWidget {
  const AjerniApp({super.key});

  @override
  ConsumerState<AjerniApp> createState() => _AjerniAppState();
}

class _AjerniAppState extends ConsumerState<AjerniApp> with SingleTickerProviderStateMixin {
  late final AnimationController _localeFade;
  // The locale actually fed to MaterialApp (fonts/RTL/text all key off this),
  // kept separate from the provider's locale so the font/direction swap only
  // happens while fully faded out — otherwise the new fonts relayout live,
  // mid-fade, which read as text visibly lagging/expanding into place.
  late Locale _appliedLocale;
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _localeFade = AnimationController(vsync: this, duration: const Duration(milliseconds: 140), value: 1);
    _appliedLocale = ref.read(localeControllerProvider);
  }

  @override
  void dispose() {
    _localeFade.dispose();
    super.dispose();
  }

  Future<void> _switchTo(Locale locale) async {
    if (_switching || locale == _appliedLocale) return;
    _switching = true;
    await _localeFade.animateTo(0, curve: Curves.easeIn);
    if (!mounted) return;
    setState(() => _appliedLocale = locale);
    await _localeFade.animateTo(1, curve: Curves.easeOut);
    if (mounted) _switching = false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Locale>(localeControllerProvider, (previous, next) => _switchTo(next));
    final router = ref.watch(routerProvider);
    if (ref.watch(connectedApiUrlProvider).isNotEmpty &&
        ref.watch(connectedAuthConfigProvider).isEnabled) {
      ref.watch(connectedSessionRestoreProvider);
    }

    final themeMode = ref.watch(connectedApiUrlProvider).isEmpty
        ? ThemeMode.light
        : ref.watch(themeControllerProvider);

    return MaterialApp.router(
      title: 'Ajerni',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(_appliedLocale),
      darkTheme: AppTheme.dark(_appliedLocale),
      themeMode: themeMode,
      locale: _appliedLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        // A solid backdrop behind the fade: at opacity 0 (mid-switch)
        // FadeTransition paints nothing, which without this showed the
        // window's raw black clear color for a frame instead of the app's
        // own background.
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: FadeTransition(
            opacity: _localeFade,
            child: child,
          ),
        );
      },
    );
  }
}

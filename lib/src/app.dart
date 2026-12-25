import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/l10n/app_localizations.dart';
import 'core/l10n/locale_controller.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/providers/auth_controller.dart';
import 'core/providers/inbox_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/connected_accounts.dart';

class AjerniApp extends ConsumerStatefulWidget {
  const AjerniApp({super.key});

  @override
  ConsumerState<AjerniApp> createState() => _AjerniAppState();
}

class _AjerniAppState extends ConsumerState<AjerniApp>
    with SingleTickerProviderStateMixin {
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
    _localeFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 1,
    );
    _appliedLocale = ref.read(localeControllerProvider);
    if (ref.read(connectedAccountsEnabledProvider)) {
      Future.microtask(() {
        if (mounted) ref.read(pushNotificationControllerProvider.notifier).initialize();
      });
    }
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
    setState(() => _appliedLocale = locale);
    await _localeFade.animateTo(1, curve: Curves.easeOut);
    _switching = false;
  }

  /// Opens the page of a tapped phone notification, once its reader is in.
  void _openTappedNotice() {
    if (ref.read(authControllerProvider).id.isEmpty) return;
    final route = ref.read(pushNotificationControllerProvider.notifier).consumePendingRoute();
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(routerProvider).push(route);
    });
  }

  void _followNotifications() {
    ref.listen(authControllerProvider.select((user) => user.id), (_, id) {
      ref.read(pushNotificationControllerProvider.notifier).syncActor(id.isEmpty ? null : id);
      _openTappedNotice();
    });
    ref.listen(pushNotificationControllerProvider, (previous, next) {
      if (next.lastForegroundEvent != null && next.lastForegroundEvent != previous?.lastForegroundEvent) {
        refreshUnread(ref);
      }
      if (next.pendingRoute != null) _openTappedNotice();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountsEnabledProvider)) _followNotifications();
    ref.listen<Locale>(
      localeControllerProvider,
      (previous, next) => _switchTo(next),
    );
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Ajerni',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(_appliedLocale),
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
          color: AppColors.sand,
          child: FadeTransition(opacity: _localeFade, child: child),
        );
      },
    );
  }
}

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_colors.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/common_widgets.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/features/admin/connected_admin_screen.dart';
import 'package:ajerni_app/src/features/auth/admin_login_screen.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/auth/market_login_screen.dart';
import 'package:ajerni_app/src/features/profile/edit_profile_screen.dart';
import 'package:ajerni_app/src/features/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _SignedInLessor extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('owner-1', 'Lina Mansour', 'lessor', true),
  );
}

class _SignedInAdmin extends ConnectedAccountController {
  @override
  ConnectedAccount? build() => const ConnectedAccount(
    ConnectedProfile('admin-1', 'Staff Reviewer', 'admin', false),
  );

  @override
  Future<void> signOut() async {
    state = null;
  }
}

Widget _wrap(Widget child, {required Locale locale, required bool dark}) {
  return ProviderScope(
    overrides: [connectedAccountProvider.overrideWith(_SignedInLessor.new)],
    child: MaterialApp(
      theme: dark ? AppTheme.dark(locale) : AppTheme.build(locale),
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  for (final dark in [false, true]) {
    for (final language in ['en', 'ar']) {
      testWidgets(
        'ProfileScreen respects light/dark surfaces, ink contrast and RTL without overflow (dark=$dark, $language)',
        (tester) async {
          tester.view.physicalSize = const Size(320, 720);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final locale = Locale(language);
          await tester.pumpWidget(
            _wrap(const ProfileScreen(), locale: locale, dark: dark),
          );
          await tester.pumpAndSettle();

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          final ctx = tester.element(find.byType(ProfileScreen));
          if (dark) {
            expect(scaffold.backgroundColor, isNot(AppColors.sand));
            expect(ctx.type.sectionHeading.color, isNot(AppColors.textMain));
            expect(ctx.type.body.color, isNot(AppColors.textBody));
          } else {
            expect(scaffold.backgroundColor, AppColors.sand);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('Dark mode sets dark scaffold surfaces on login & edit screens', (
    tester,
  ) async {
    const locale = Locale('en');
    for (final screen in const [
      MarketLoginScreen(role: UserRole.tenant),
      AdminLoginScreen(),
      EditProfileScreen(),
    ]) {
      await tester.pumpWidget(_wrap(screen, locale: locale, dark: true));
      await tester.pumpAndSettle();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, isNot(AppColors.sand));
      expect(scaffold.backgroundColor, isNot(AppColors.card));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Arabic RTL does not double-flip matchTextDirection icons on MarketLoginScreen & DirectionalIcon',
    (tester) async {
      const locale = Locale('ar');
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              DirectionalIcon(Icons.chevron_right),
              Expanded(child: MarketLoginScreen(role: UserRole.tenant)),
            ],
          ),
          locale: locale,
          dark: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward), findsNothing);
      final directional = find.byType(DirectionalIcon);
      // Flutter's Icon adds exactly one Transform for matchTextDirection icons
      // in RTL; DirectionalIcon must not wrap a second Transform around it.
      expect(
        find.descendant(of: directional, matching: find.byType(Transform)),
        findsOneWidget,
      );
    },
  );

  testWidgets('Admin sign-out returns to /welcome instead of dead-end denial', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/browse/account/admin',
      routes: [
        GoRoute(
          path: '/welcome',
          builder: (_, _) => const Scaffold(body: Text('WELCOME_SENTINEL')),
        ),
        GoRoute(
          path: '/browse/account/admin',
          builder: (_, _) => const ConnectedAdminScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [connectedAccountProvider.overrideWith(_SignedInAdmin.new)],
        child: MaterialApp.router(
          theme: AppTheme.build(const Locale('en')),
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(find.text('WELCOME_SENTINEL'), findsOneWidget);
  });
}

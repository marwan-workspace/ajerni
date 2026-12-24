// Every screen has to survive the hardest phone we support: a small display,
// both languages, and text at normal and double size. An overflow throws, so
// simply opening each screen is the check.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/providers/deal_controller.dart';
import 'package:ajerni_app/src/core/providers/repository_providers.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';

const _signedOut = ['/welcome', '/login', '/admin-login'];
const _tenant = [
  '/home', '/notifications', '/rentals', '/valuation', '/profile', '/details/l1',
  '/make-offer/l1', '/search-filters', '/verify-contract', '/edit-profile',
  '/settings', '/help', '/privacy', '/copilot', '/inbox', '/saved-searches', '/saved-listings',
  '/compare', '/reports', '/identity', '/not-a-page',
];
const _owner = ['/home', '/my-listings', '/create-listing', '/edit-listing/l1', '/create-contract/l1', '/ownership', '/profile'];

const _journey = ['/rentals', '/owner-offer', '/counter-offer', '/verify', '/review', '/sign', '/signed'];

Future<void> _loadFonts() async {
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

void main() {
  setUpAll(_loadFonts);

  for (final language in ['en', 'ar']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Screens fit a small phone in $language at text size $scale', (tester) async {
        SharedPreferences.setMockInitialValues({'ajerni_locale': language});
        tester.view.physicalSize = const Size(320, 600);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        final container = ProviderContainer();
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AjerniApp()));
        await tester.pump(const Duration(seconds: 1));
        final router = container.read(routerProvider);
        final auth = container.read(authControllerProvider.notifier);
        // Collect every failure with its source line, not just the first.
        final broken = <String>{};
        var current = '';
        final original = FlutterError.onError;
        FlutterError.onError = (details) {
          final source = RegExp(r'[\w/]+\.dart:\d+').firstMatch('$details')?.group(0);
          broken.add('$current: ${'${details.exception}'.split('\n').first} ($source)');
        };

        Future<void> visit(String route) async {
          current = route;
          router.go(route);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 400));
          }
          // Lists only lay out what is visible, so scroll through as well.
          final page = find.byType(Scrollable).hitTestable();
          if (page.evaluate().isNotEmpty) {
            for (var i = 0; i < 6; i++) {
              await tester.drag(page.first, const Offset(0, -450), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 300));
            }
          }
        }

        for (final route in _signedOut) {
          await visit(route);
        }
        await auth.continueAsRole(UserRole.tenant);
        for (final route in _tenant) {
          await visit(route);
        }
        await auth.continueAsRole(UserRole.owner);
        for (final route in _owner) {
          await visit(route);
        }
        final deal = container.read(dealControllerProvider.notifier)
          ..startOffer(
            listing: (await container.read(listingsProvider.future)).first,
            tenantName: 'Abdulrahman Al-Khasawneh Al-Majali',
            tenantInitials: 'AM',
            amount: 12500,
            durationMonths: 24,
            moveInDate: DateTime(2027, 12, 28),
            message: 'A long note about moving in, ' * 12,
          )
          ..ownerSendsCounter(13250);
        for (final route in _journey) {
          await visit(route);
        }
        deal.tenantAcceptsCounter();
        await visit('/rentals');
        FlutterError.onError = original;
        expect(broken, isEmpty, reason: broken.join('\n'));
      });
    }
  }

  testWidgets('A listing that is gone and a bad link both explain themselves', (tester) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AjerniApp()));
    await tester.pumpAndSettle();
    await container.read(authControllerProvider.notifier).continueAsRole(UserRole.tenant);

    container.read(routerProvider).go('/details/gone');
    await tester.pumpAndSettle();
    expect(find.text('Listing unavailable'), findsOneWidget);

    container.read(routerProvider).go('/no-such-page');
    await tester.pumpAndSettle();
    expect(find.text('This page does not exist.'), findsOneWidget);
    await tester.tap(find.text('Go to Home'));
    await tester.pumpAndSettle();
    expect(find.text('Amman, Jordan'), findsOneWidget);
  });
}

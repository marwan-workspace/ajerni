// Looking around without an account: homes are open, everything private asks to
// log in, and logging in goes on from the same page.
import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/router/app_router.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/auth/login_screen.dart';
import 'package:ajerni_app/src/features/auth/welcome_screen.dart';
import 'package:ajerni_app/src/features/home/home_screen.dart';
import 'package:ajerni_app/src/features/listing/listing_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_fonts.dart';

const _home = {
  'id': 'home-1',
  'title': 'Bright flat',
  'city': 'Amman',
  'neighborhood': 'Khalda',
  'monthlyRent': {'amount': '350.250', 'currency': 'JOD'},
};

void main() {
  setUpAll(loadAppFonts);
  late List<String> calls;
  late String actor;

  Future<ProviderContainer> open(WidgetTester tester, {String language = 'en', double scale = 1}) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': language});
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    calls = [];
    actor = 'me';
    http.Response json(Object body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
    final client = MockClient((request) async {
      final path = request.url.path;
      calls.add('${request.method} $path${request.headers.keys.any((k) => k.toLowerCase() == 'authorization') ? ' signed' : ''}');
      if (path == '/auth/v1/token') return json({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600});
      if (path.endsWith('/profiles/me')) {
        return json({'id': actor, 'full_name': 'Test Person', 'role': 'tenant', 'is_verified': false});
      }
      if (path.endsWith('/conversations/c1')) {
        if (actor != 'me') return http.Response('', 403);
        return json({
          'id': 'c1', 'propertyId': 'home-1', 'inquirerId': 'me',
          'ownerId': 'owner', 'createdAt': '2026-12-25T10:00:00Z',
        });
      }
      if (path.endsWith('/conversations/c1/messages')) {
        return json({
          'items': [
            {'id': 'm1', 'senderId': 'owner', 'body': 'Private reply', 'createdAt': '2026-12-25T10:00:00Z'},
          ],
          'nextCursor': null,
        });
      }
      if (path.endsWith('/properties/home-1')) return json(_home);
      if (path.endsWith('/properties')) return json({'items': [_home], 'nextCursor': null});
      return json({'items': <Object>[], 'nextCursor': null});
    });
    final container = ProviderContainer(
      overrides: [
        connectedAccountsEnabledProvider.overrideWithValue(true),
        connectedApiProvider.overrideWithValue(ConnectedApi('https://api.ajerni.test/api/v1', client)),
        connectedAccountRepositoryProvider.overrideWithValue(
          ConnectedAccountRepository(
            ConnectedApi('https://api.ajerni.test/api/v1', client),
            ConnectedApi('https://auth.ajerni.test', client),
            'sb_publishable_fixture',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AjerniApp()));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> browse(WidgetTester tester, {String language = 'en'}) async {
    final action = find.text(language == 'ar' ? 'التصفح دون حساب' : 'Browse without an account');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  testWidgets('a visitor sees homes with their exact rent, without any signed request', (tester) async {
    final container = await open(tester);
    await browse(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    container.read(routerProvider).push('/details/home-1');
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetailsScreen), findsOneWidget);
    expect(find.textContaining('350.25 JOD', findRichText: true), findsWidgets);
    expect(calls.where((call) => call.endsWith('signed')), isEmpty);
  });

  testWidgets('a private action asks to log in, then returns to the same home', (tester) async {
    final container = await open(tester);
    await browse(tester);
    container.read(routerProvider).push('/details/home-1');
    await tester.pumpAndSettle();
    for (final action in ['Make an offer', 'Message owner']) {
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget, reason: action);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ListingDetailsScreen), findsOneWidget, reason: action);
    }
    expect(calls.where((call) => call.endsWith('signed')), isEmpty);

    await tester.tap(find.text('Message owner'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'me@example.test');
    await tester.enterText(find.byType(TextField).last, 'pw');
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(container.read(authControllerProvider).role, UserRole.tenant);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(ListingDetailsScreen), findsOneWidget);
  });

  testWidgets('private pages stay closed to a visitor', (tester) async {
    final container = await open(tester);
    final router = container.read(routerProvider);
    // Without choosing to look around, every page leads to the start.
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);

    await browse(tester);
    for (final page in ['/inbox', '/edit-profile', '/offers/1', '/contracts/1', '/conversation/1', '/my-listings', '/copilot']) {
      router.go(page);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget, reason: page);
    }
    router.go('/admin');
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(calls.where((call) => call.endsWith('signed')), isEmpty);
  });

  testWidgets('changing accounts discards a retained chat before the next poll', (tester) async {
    final container = await open(tester);
    final auth = container.read(authControllerProvider.notifier);
    await auth.signIn('me@example.test', 'pw', role: UserRole.tenant);
    await tester.pumpAndSettle();
    container.read(routerProvider).go('/conversation/c1');
    await tester.pumpAndSettle();
    expect(find.text('Private reply'), findsOneWidget);
    actor = 'second';
    await auth.signIn('second@example.test', 'pw', role: UserRole.tenant);
    await tester.pumpAndSettle();
    expect(find.text('Private reply'), findsNothing);
    expect(calls.where((path) => path.endsWith('/conversations/c1/messages signed')), hasLength(1));
  });

  testWidgets('signing out ends looking around too', (tester) async {
    final container = await open(tester);
    await browse(tester);
    final auth = container.read(authControllerProvider.notifier);
    await auth.signIn('me@example.test', 'pw', role: UserRole.tenant);
    await tester.pumpAndSettle();
    auth.logOut();
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  for (final language in ['en', 'ar']) {
    testWidgets('visitor pages fit a small phone with large text in $language', (tester) async {
      final container = await open(tester, language: language, scale: 2);
      await browse(tester, language: language);
      for (final tab in ['/notifications', '/rentals', '/valuation', '/profile']) {
        container.read(routerProvider).go(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
      expect(calls.where((call) => call.endsWith('signed')), isEmpty);
    });
  }
}

import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/providers/listing_filter.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/profile/saved_searches_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('reopen only the signed-in user’s saved filters and clear them at logout', (tester) async {
    final client = MockClient((req) async {
      final data = switch (req.url.path) {
        '/auth/v1/token' => {'access_token': 'a', 'refresh_token': 'r', 'expires_in': 3600},
        '/profiles/me' => {'id': 'u1', 'full_name': 'Renter', 'role': 'tenant', 'is_verified': false},
        '/saved-searches' => {
          'items': [
            {
              'id': 's1',
              'name': 'My saved apartment',
              'city': 'Amman',
              'minPriceJod': '220.001',
              'maxPriceJod': '350.255',
            },
          ],
        },
        '/auth/v1/logout' => {},
        _ => throw StateError('Unexpected route ${req.url.path}'),
      };
      if (req.url.path == '/saved-searches') expect(req.headers['authorization'], 'Bearer a');
      return http.Response(jsonEncode(data), 200, headers: {'content-type': 'application/json'});
    });
    addTearDown(client.close);
    final container = ProviderContainer(
      overrides: [
        connectedAccountsEnabledProvider.overrideWithValue(true),
        connectedAccountRepositoryProvider.overrideWithValue(
          ConnectedAccountRepository(
            ConnectedApi('https://api.ajerni.test', client),
            ConnectedApi('https://auth.ajerni.test', client),
            'sb_publishable_fixture',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final auth = container.read(authControllerProvider.notifier);
    await auth.signIn('renter@example.test', 'fixture', role: UserRole.tenant);
    final router = GoRouter(
      initialLocation: '/saved-searches',
      routes: [
        GoRoute(path: '/saved-searches', builder: (_, _) => const SavedSearchesScreen()),
        GoRoute(path: '/home', builder: (_, _) => const Text('Results')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.build(const Locale('en')),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('My saved apartment'), findsOneWidget);
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.text('Results'), findsOneWidget);
    expect(container.read(listingFilterProvider).price, const RangeValues(220.001, 350.255));
    expect(container.read(listingFilterProvider).query, 'Amman');
    auth.logOut();
    await tester.pumpAndSettle();
    expect(container.read(listingFilterProvider).isActive, isFalse);
  });
}

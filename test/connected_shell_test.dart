import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('leaving the sign-in tab discards unsubmitted credentials', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    const url = 'https://api.ajerni.test/api/v1';
    const key = 'sb_publishable_fixture';
    final client = ConnectedApi(
      url,
      MockClient(
        (_) async => http.Response('{"items":[],"nextCursor":null}', 200),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(url),
          publicListingsRepositoryProvider.overrideWithValue(
            PublicListingsRepository(client),
          ),
          connectedAuthConfigProvider.overrideWithValue(
            const ConnectedAuthConfig('https://auth.ajerni.test', key),
          ),
          connectedAccountRepositoryProvider.overrideWithValue(
            ConnectedAccountRepository(client, client, key),
          ),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('browse-as-guest')));
    await tester.tap(find.byKey(const ValueKey('browse-as-guest')));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await tester.tap(find.text('Messages'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'synthetic@example.test',
    );
    await tester.enterText(find.byType(TextField).last, 'unfinished');
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My rentals'));
    await tester.pumpAndSettle();
    final form = tester.widgetList<TextField>(find.byType(TextField));
    expect(form, hasLength(2));
    expect(form.every((field) => field.controller!.text.isEmpty), isTrue);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('unconfigured app never signs into a fictional account', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    await tester.pumpWidget(const ProviderScope(child: AjerniApp()));
    await tester.pumpAndSettle();
    expect(find.text('Continue as a tenant'), findsNothing);
    expect(find.text('Ajerni is unavailable'), findsOneWidget);
  });

  for (final ar in [false, true]) {
    testWidgets('compact discovery preserves search on tab change, Arabic $ar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = ar
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'ajerni_locale': ar ? 'ar' : 'en',
      });
      const api = 'https://api.ajerni.test/api/v1';
      int requests = 0;
      final repo = PublicListingsRepository(
        ConnectedApi(
          api,
          MockClient((request) async {
            requests++;
            return http.Response(
              '{"items":[{"title":"Amman studio","city":"Amman","id":"a","listingPurpose":"rent","monthlyRent":{"amount":"321.250","currency":"JOD"}}],"nextCursor":null}',
              200,
            );
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(api),
            publicListingsRepositoryProvider.overrideWithValue(repo),
          ],
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(ar ? 'تصفية' : 'Filters'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Irbid');
      await tester.tap(find.byIcon(Icons.explore_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Irbid'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Irbid'), findsOneWidget);
      expect(requests, 1);
      expect(tester.takeException(), isNull);
    });
  }
}

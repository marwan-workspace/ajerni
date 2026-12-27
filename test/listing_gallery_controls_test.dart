import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/auth_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/models/app_user.dart';
import 'package:ajerni_app/src/data/repositories/connected_accounts.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/features/listing/connected_listing_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/app_fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  for (final lang in ['en', 'ar']) {
    testWidgets('Owner can retry a photo and cancel removal in $lang', (
      tester,
    ) async {
      var reads = 0;
      var deletes = 0;
      const photos = '/api/v1/properties/mine/property/photos';
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path == '$photos/photo/content') {
          reads++;
          if (reads == 1) return http.Response('', 503);
          return http.Response.bytes(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR42mNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII=',
            ),
            200,
          );
        }
        if (path == '$photos/photo' && request.method == 'DELETE') {
          deletes++;
          return http.Response('', 204);
        }
        final body = switch (path) {
          '/auth/v1/token' => {
            'access_token': 'a',
            'refresh_token': 'r',
            'expires_in': 3600,
          },
          '/api/v1/profiles/me' => {
            'id': 'owner',
            'full_name': 'Fixture Owner',
            'role': 'lessor',
            'is_verified': false,
          },
          photos => {
            'items': [
              {'id': 'photo', 'position': 1},
            ],
          },
          _ => throw StateError('Unexpected request $path'),
        };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final container = ProviderContainer(
        overrides: [
          connectedAccountsEnabledProvider.overrideWithValue(true),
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
      await container
          .read(authControllerProvider.notifier)
          .signIn('owner@example.test', 'pw', role: UserRole.owner);
      final locale = Locale(lang);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.build(locale),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const Scaffold(
              body: OwnerListingGallery(propertyId: 'property'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(OwnerListingGallery));
      final retry = find.byTooltip(context.t('retryListingPhoto'));
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(retry, findsNothing);
      expect(find.byType(Image), findsOneWidget);
      final remove = MaterialLocalizations.of(context).deleteButtonTooltip;
      await tester.tap(find.byTooltip(remove));
      await tester.pumpAndSettle();
      expect(find.text(context.t('confirmRemoveListingPhoto')), findsOneWidget);
      await tester.tap(find.text(context.t('cancel')));
      await tester.pumpAndSettle();
      expect(deletes, 0);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip(remove));
      await tester.pumpAndSettle();
      await tester.tap(find.text(remove));
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(find.byType(Image), findsNothing);
    });
  }
}

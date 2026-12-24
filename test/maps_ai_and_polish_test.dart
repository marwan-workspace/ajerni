import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/l10n/locale_controller.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/repositories/connected_account_repository.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/copilot/copilot_bubble.dart';
import 'package:ajerni_app/src/features/home/listings_map_view.dart';
import 'package:ajerni_app/src/features/listing/public_discovery_screen.dart';
import 'package:ajerni_app/src/features/moderation/false_listing_signals_screen.dart';
import 'package:ajerni_app/src/features/valuation/price_estimate_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _ActorAccount extends ConnectedAccountController {
  @override
  ConnectedAccount build() => const ConnectedAccount(
    ConnectedProfile('actor-1', 'Synthetic User', 'tenant', true),
  );
}

class _FakeAuthRepo extends Fake implements ConnectedAccountRepository {
  _FakeAuthRepo(this._respond);
  final Future<http.Response> Function(String method, List<String> path, Object? body)
  _respond;

  @override
  Future<http.Response> sendAuthenticated(
    String method,
    List<String> path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? commandKey,
  }) => _respond(method, path, body);
}

class _FakeModerationRepo extends Fake implements ListingModerationRepository {
  @override
  Future<List<FalseListingSignal>> falseListingSignals() async => [
    FalseListingSignal.fromJson({
      'first': {'id': 'l-1', 'title': 'Khalda 2BR', 'city': 'Amman'},
      'second': {'id': 'l-2', 'title': 'Abdoun 2BR', 'city': 'Amman'},
    }),
  ];
}

PublicListing _sampleListing(String id, String title, int latE2, int lngE2) =>
    PublicListing(
      id: id,
      title: title,
      city: 'Amman',
      neighborhood: 'Khalda',
      purpose: PublicListingPurpose.rent,
      monthlyRentJod: '375.000',
      bedrooms: 2,
      bathrooms: 2,
      areaSqm: 110,
      propertyType: 'apartment',
      mapPin: ListingMapPoint(latE2, lngE2),
    );

void main() {
  group('Native map spatial clustering', () {
    test('clusters nearby pins at low zoom and separates them at high zoom', () {
      final listings = [
        _sampleListing('a', 'Khalda North', 3200, 3584),
        _sampleListing('b', 'Khalda South', 3196, 3586),
        _sampleListing('c', 'Aqaba Home', 2952, 3500),
      ];
      final zoomedOut = clusterPublicListings(listings, zoom: 9);
      expect(zoomedOut, hasLength(2));
      expect(zoomedOut.first.matches, hasLength(2));
      expect(zoomedOut.last.matches, hasLength(1));

      final zoomedIn = clusterPublicListings(listings, zoom: 13.5);
      expect(zoomedIn, hasLength(3));
    });

    test('keeps overlapping identical coordinates grouped at max zoom', () {
      final listings = [
        _sampleListing('a', 'Pin 1', 3200, 3584),
        _sampleListing('b', 'Pin 2', 3200, 3584),
      ];
      final clusters = clusterPublicListings(listings, zoom: 16);
      expect(clusters, hasLength(1));
      expect(clusters.single.matches, hasLength(2));
    });
  });

  group('Discovery natural-language removable filter chips & map preview sync', () {
    testWidgets(
      'shows editable inferred chips, removes individual filter cleanly, and syncs map preview cards',
      (tester) async {
        final queries = <Map<String, String>>[];
        final client = MockClient((request) async {
          queries.add(request.url.queryParameters);
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': '00dd7600-4452-4000-8000-000000000001',
                  'title': 'Sunny Khalda Apartment',
                  'city': 'Amman',
                  'neighborhood': 'Khalda',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'currency': 'JOD', 'amount': '375.000'},
                  'bedrooms': 3,
                  'bathrooms': 2,
                  'areaSqm': 135,
                  'propertyType': 'apartment',
                  'amenities': ['furnished'],
                  'mapPin': {'latitudeE2': 3200, 'longitudeE2': 3584},
                },
                {
                  'id': '00dd7600-4452-4000-8000-000000000002',
                  'title': 'Abdoun Residence',
                  'city': 'Amman',
                  'neighborhood': 'Abdoun',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'currency': 'JOD', 'amount': '420.500'},
                  'mapPin': {'latitudeE2': 3194, 'longitudeE2': 3588},
                },
              ],
              'nextCursor': null,
            }),
            200,
          );
        });
        addTearDown(client.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeControllerProvider.overrideWith((_) => LocaleController()),
              publicListingsRepositoryProvider.overrideWithValue(
                PublicListingsRepository(
                  ConnectedApi('https://api.ajerni.test/api/v1', client),
                ),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              theme: AppTheme.build(const Locale('en')),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const PublicDiscoveryScreen(explore: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open natural-language search and suggest filters.
        await tester.tap(find.text('Search in your own words'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).first,
          'Furnished 3 bedroom apartment in Khalda for rent under 450 JOD',
        );
        await tester.tap(find.text('Suggest filters'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('active-filter-neighborhood')), findsOneWidget);
        expect(find.byKey(const ValueKey('active-filter-minBedrooms')), findsOneWidget);
        expect(find.byKey(const ValueKey('active-filter-amenity:furnished')), findsOneWidget);

        // Remove one inferred filter individually and verify re-query reflects removal.
        final callsBefore = queries.length;
        final deleteIcon = find.byTooltip('Remove Neighborhood: Khalda');
        await tester.scrollUntilVisible(
          deleteIcon,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(deleteIcon);
        await tester.pumpAndSettle();
        expect(queries.length, greaterThan(callsBefore));
        expect(queries.last['neighborhood'], isNull);
        expect(queries.last['minBedrooms'], '3');

        // Switch to Map view and verify synchronized preview cards & privacy notice.
        await tester.drag(find.byType(ListView).first, const Offset(0, 300));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Map'));
        await tester.pumpAndSettle();
        final previewFinder = find.byKey(
          const ValueKey('map-preview-00dd7600-4452-4000-8000-000000000001'),
        );
        await tester.scrollUntilVisible(
          previewFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Approximate owner-approved areas'), findsOneWidget);
        expect(previewFinder, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AI interfaces: Legal Copilot, Valuation, and False Listings Detection', () {
    testWidgets(
      'Legal Copilot shows official source badge, follow-up questions, refusal styling, and zero provider names',
      (tester) async {
        var step = 0;
        final repo = _FakeAuthRepo((method, path, body) async {
          step++;
          if (step == 1) {
            return http.Response(
              jsonEncode({
                'status': 'matched',
                'mode': 'local',
                'notice': 'General information only. Consult a Jordanian lawyer.',
                'sources': [
                  {
                    'reference': 'Jordanian Civil Code · Article 695',
                    'summary': 'Routine maintenance responsibilities summary.',
                    'url': 'https://www.mol.gov.jo/civil-code.pdf#page=151',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({
              'status': 'unsupported',
              'sources': [],
              'mode': 'local',
              if (step == 3) 'needsContext': true,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(_ActorAccount.new),
              connectedAccountRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              theme: AppTheme.build(const Locale('en')),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const CopilotScreen(actor: 'actor-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Who handles routine rental repairs?'));
        await tester.pumpAndSettle();

        expect(find.text('Official Jordanian reference'), findsOneWidget);
        expect(find.text('Suggested follow-up questions'), findsOneWidget);
        expect(find.textContaining('Gemini'), findsNothing);

        // Unsupported question renders structured refusal card.
        await tester.enterText(find.byType(TextField), 'What is the weather?');
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
        expect(find.text('Outside supported rental scope'), findsOneWidget);

        // A covered topic without rental wording asks for context instead.
        await tester.enterText(find.byType(TextField), 'Who handles repairs?');
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
        expect(find.text('More detail needed'), findsOneWidget);
        expect(
          find.textContaining('Mention the tenant, landlord or lease'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Valuation displays uncertainty card and Arabic localized units cleanly',
      (tester) async {
        final repo = _FakeAuthRepo((method, path, body) async {
          if (method == 'GET') {
            return http.Response(
              jsonEncode([
                {
                  'name': 'Khalda',
                  'mode': 'sale',
                  'asOf': '2026-11-01',
                  'bedrooms': [3],
                  'conditions': ['new'],
                  'minArea': 100,
                  'maxArea': 250,
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({
              'status': 'estimate',
              'mode': 'sale',
              'jod': 98000,
              'lowerJod': 90000,
              'upperJod': 106000,
              'asOf': '2026-11-01',
              'count': 42,
              'tested': 10,
              'totalTestRows': 12,
              'maeJod': 6500,
              'coveragePercent': 83,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(_ActorAccount.new),
              connectedAccountRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              locale: const Locale('ar'),
              theme: AppTheme.build(const Locale('ar')),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const ValuationScreen(actor: 'actor-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Pick district, bedrooms, age, enter area, submit.
        await tester.tap(find.text('الحي'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Khalda').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('غرف النوم'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('3').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('عمر البناء'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('أقل من سنة').last);
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '١٥٠');
        await tester.pumpAndSettle();
        expect(find.textContaining('م²'), findsWidgets);

        await tester.scrollUntilVisible(
          find.text('عرض السعر المطلوب'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('عرض السعر المطلوب'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('حدود الدقة والبيانات'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('حدود الدقة والبيانات'), findsOneWidget);
        expect(find.textContaining('JResi-Jordan'), findsOneWidget);
        expect(find.textContaining('د.أ'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'False Listings Detection distinguishes evidence signal from confirmed violation',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectedAccountProvider.overrideWith(_ActorAccount.new),
              listingModerationRepositoryProvider.overrideWithValue(
                _FakeModerationRepo(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('en'),
              theme: AppTheme.build(const Locale('en')),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: const FalseListingSignalsScreen(actorId: 'actor-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Signal for human review · Not a confirmed violation'),
          findsOneWidget,
        );
        expect(find.textContaining('Detection rule'), findsOneWidget);
        expect(find.text('Review in moderation queue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

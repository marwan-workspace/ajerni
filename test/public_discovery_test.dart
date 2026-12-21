import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/auth/connected_account_screen.dart';
import 'package:ajerni_app/src/features/listing/listing_comparison_screen.dart';
import 'package:ajerni_app/src/features/listing/public_listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _base = 'https://api.ajerni.test/api/v1';
const _id = '5ce1280e-7038-48fa-81bc-49988147cb40';
final _listing = <String, Object?>{
  'id': _id,
  'title': 'Verified fixture flat',
  'city': 'Amman',
  'listingPurpose': 'both',
  'description': 'Public fixture description',
  'monthlyRent': {'amount': '350.250', 'currency': 'JOD'},
  'salePrice': {'amount': '85650.000', 'currency': 'JOD'},
  'addressLine': 'Private fixture address',
};

class _ComparisonAccount extends ConnectedAccountController {
  void signInForTest() => state = const ConnectedAccount(null);
}

void main() {
  testWidgets(
    'natural-language suggestions reach the typed listing API only after Search',
    (tester) async {
      tester.view.physicalSize = const Size(480, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
      final queries = <Map<String, String>>[];
      final repository = PublicListingsRepository(
        ConnectedApi(
          _base,
          MockClient((request) async {
            queries.add(request.url.queryParameters);
            return http.Response('{"items":[],"nextCursor":null}', 200);
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(_base),
            publicListingsRepositoryProvider.overrideWithValue(repository),
          ],
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search in your own words'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'إيجار في عمّان أقل من ٣٥٠ دينار ومفروشة',
      );
      await tester.tap(find.text('Suggest filters'));
      await tester.pumpAndSettle();
      expect(queries, [
        {'limit': '20'},
      ]);
      expect(find.text('Amman'), findsOneWidget);
      expect(find.text('350'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();
      expect(queries.last, {
        'limit': '20',
        'city': 'Amman',
        'purpose': 'rent',
        'maxPriceJod': '350',
        'amenities': 'furnished',
      });
      final phrase = find.widgetWithText(
        TextField,
        'Describe the property you want',
      );
      await tester.enterText(phrase, 'rent in Amman or Aqaba under 300 USD');
      await tester.tap(find.text('Suggest filters'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'The phrase mentions more than one city. Choose a city in the filters.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'The budget is unclear or unsupported. Enter a range in JOD.',
        ),
        findsOneWidget,
      );
      expect(queries, hasLength(2));
      await tester.enterText(phrase, 'rent in Irbid');
      await tester.tap(find.text('Suggest filters'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Your existing filters took priority over suggestions for those fields.',
        ),
        findsOneWidget,
      );
      expect(find.text('Amman'), findsOneWidget);
    },
  );
  test('comparison is bounded and clears when the account changes', () {
    final container = ProviderContainer(
      overrides: [
        connectedAccountProvider.overrideWith(_ComparisonAccount.new),
      ],
    );
    addTearDown(container.dispose);
    final selection = container.read(listingComparisonProvider.notifier);

    for (final id in ['1', '2', '3', '4']) {
      selection.toggle(id);
    }
    expect(container.read(listingComparisonProvider), ['1', '2', '3']);
    selection.toggle('2');
    selection.toggle('4');
    expect(container.read(listingComparisonProvider), ['1', '3', '4']);

    final account = container.read(connectedAccountProvider.notifier);
    (account as _ComparisonAccount).signInForTest();
    expect(container.read(listingComparisonProvider), isEmpty);
  });

  testWidgets('compares current public prices and drops unavailable details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    const secondId = '44c50472-2c33-4b3d-9cf2-5369076026a0';
    final second = {
      ..._listing,
      'id': secondId,
      'title': 'Second fixture flat',
      'monthlyRent': {'amount': '411.500', 'currency': 'JOD'},
    };
    final detailReads = <String>[];
    var secondAvailable = true;
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient((request) async {
          expect(request.headers.containsKey('authorization'), false);
          final path = request.url.path;
          if (path == '/api/v1/properties') {
            return http.Response(
              jsonEncode({
                'items': [_listing, second],
                'nextCursor': null,
              }),
              200,
            );
          }
          final id = request.url.pathSegments.last;
          detailReads.add(id);
          if (id == secondId && !secondAvailable) return http.Response('', 404);
          return http.Response(
            jsonEncode(id == secondId ? second : _listing),
            200,
          );
        }),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_base),
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();

    final results = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    for (final name in ['Verified fixture flat', 'Second fixture flat']) {
      final card = find.widgetWithText(PublicListingCard, name);
      await tester.scrollUntilVisible(card, 120, scrollable: results);
      final chip = find.descendant(of: card, matching: find.byType(FilterChip));
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip.hitTestable());
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Compare listings (2/3)'));
    await tester.pumpAndSettle();
    expect(detailReads, unorderedEquals([_id, secondId]));
    expect(find.textContaining('350.250'), findsOneWidget);
    expect(find.textContaining('411.500'), findsOneWidget);
    expect(find.text('Private fixture address'), findsNothing);

    secondAvailable = false;
    await tester.tap(find.byTooltip('Refresh comparison'));
    await tester.pumpAndSettle();
    expect(find.text('This listing is unavailable'), findsOneWidget);
    expect(find.textContaining('411.500'), findsNothing);
    expect(find.textContaining('350.250'), findsOneWidget);
  });

  test(
    'keeps independent price bounds, safe URL and exact JOD values',
    () async {
      final repository = PublicListingsRepository(
        ConnectedApi(
          _base,
          MockClient((request) async {
            expect(request.url.path, '/api/v1/properties');
            expect(request.url.queryParameters, {
              'limit': '20',
              'cursor': _id,
              'city': 'Amman',
              'purpose': 'sale',
              'minPriceJod': '85600.250',
            });
            expect(request.headers.containsKey('authorization'), false);
            return http.Response(
              jsonEncode({
                'items': [_listing],
                'nextCursor': null,
              }),
              200,
            );
          }),
        ),
      );
      final page = await repository.browse(
        const PublicListingQuery(
          city: 'Amman',
          purpose: DiscoveryPurpose.sale,
          min: '85600.250',
        ),
        cursor: _id,
      );
      expect(page.items.single.monthlyRentJod, '350.250');
      expect(page.items.single.salePriceJod, '85650.000');
      expect(page.items.single.purpose, PublicListingPurpose.both);
      expect(page.nextCursor, isNull);
    },
  );

  test('local cleartext is debug-only and price ranges require a purpose', () {
    expect(
      firstPartyUri('http://10.0.2.2:3000/api/v1', allowDebugHttp: true).host,
      '10.0.2.2',
    );
    expect(
      () => firstPartyUri('http://10.0.2.2:3000/api/v1', allowDebugHttp: false),
      throwsFormatException,
    );
    expect(
      () => firstPartyUri('http://example.com/api/v1', allowDebugHttp: true),
      throwsFormatException,
    );
    expect(const PublicListingQuery(min: '350').isValid, false);
    expect(
      const PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        min: '400',
        max: '350',
      ).isValid,
      false,
    );
    expect(
      const PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        min: '0.001',
      ).isValid,
      true,
    );
    expect(
      const PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        min: '0.0001',
      ).isValid,
      false,
    );
  });

  testWidgets('map groups public pins and keeps older listings in list view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final queries = <Map<String, String>>[];
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient((request) async {
          queries.add(request.url.queryParameters);
          const pin = {'latitudeE2': 3194, 'longitudeE2': 3592};
          return http.Response(
            jsonEncode({
              'items': [
                _listing,
                {
                  ..._listing,
                  'id': 'off-grid',
                  'title': 'Off grid',
                  'mapPin': {'latitudeE2': 3195, 'longitudeE2': 3592},
                },
                {
                  ..._listing,
                  'id': 'out-of-area',
                  'title': 'Out of area',
                  'mapPin': {'latitudeE2': 3400, 'longitudeE2': 3592},
                },
                {
                  ..._listing,
                  'id': 'pinned-1',
                  'title': 'Near the park',
                  'mapPin': pin,
                },
                {
                  ..._listing,
                  'id': 'pinned-2',
                  'title': 'Near the station',
                  'mapPin': pin,
                },
              ],
              'nextCursor': null,
            }),
            200,
          );
        }),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_base),
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verified fixture flat'), findsOneWidget);
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    final coverage = find.text('2 of 5 loaded listings have a public map pin.');
    await tester.ensureVisible(coverage);
    await tester.pumpAndSettle();
    expect(coverage, findsOneWidget);
    await tester.tap(find.byTooltip('2 listings in this area'));
    await tester.pumpAndSettle();
    expect(find.text('Near the park'), findsOneWidget);
    expect(find.text('Near the station'), findsOneWidget);
    expect(find.text('Off grid'), findsNothing);
    expect(find.text('Out of area'), findsNothing);
    expect(find.text('Verified fixture flat'), findsNothing);
    expect(queries, [
      {'limit': '20'},
    ]);
  });

  test(
    'serializes advanced browse filters without changing saved searches',
    () {
      const filters = PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        min: '300',
        neighborhood: 'Jabal Amman',
        amenities: {'parking', 'balcony'},
        radius: ListingRadius(ListingMapPoint(3194, 3592), 10),
      );
      expect(filters.isValid, true);
      expect(filters.hasAreaFilters, true);
      expect(filters.parameters(null), {
        'limit': '20',
        'purpose': 'rent',
        'city': 'Amman',
        'minPriceJod': '300',
        'neighborhood': 'Jabal Amman',
        'amenities': 'parking,balcony',
        'centerLatitudeE2': '3194',
        'centerLongitudeE2': '3592',
        'radiusKm': '10',
      });
      expect(filters.filterParameters, {
        'purpose': 'rent',
        'city': 'Amman',
        'minPriceJod': '300',
      });
    },
  );

  testWidgets(
    'connected guest can open a listing and receives only its public fields',
    (tester) async {
      SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
      final paths = <String>[];
      final repository = PublicListingsRepository(
        ConnectedApi(
          _base,
          MockClient((request) async {
            paths.add(request.url.path);
            final payload = request.url.path.endsWith(_id)
                ? _listing
                : {
                    'items': [_listing],
                    'nextCursor': null,
                  };
            return http.Response(jsonEncode(payload), 200);
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectedApiUrlProvider.overrideWithValue(_base),
            publicListingsRepositoryProvider.overrideWithValue(repository),
          ],
          child: const AjerniApp(),
        ),
      );
      await tester.pumpAndSettle();
      final title = find.text('Verified fixture flat');
      await tester.scrollUntilVisible(
        title.hitTestable(),
        120,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(title.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Public fixture description'), findsOneWidget);
      expect(find.text('Private fixture address'), findsNothing);
      expect(paths, ['/api/v1/properties', '/api/v1/properties/$_id']);
    },
  );

  testWidgets('Home filter chips apply the selected public criteria together', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final queries = <Map<String, String>>[];
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient((request) async {
          queries.add(request.url.queryParameters);
          return http.Response('{"items":[],"nextCursor":null}', 200);
        }),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_base),
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder control) async {
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      await tester.tap(control);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Filters'));
    await tap(find.text('Neighborhood, amenities and distance'));
    await tap(find.widgetWithText(ChoiceChip, 'Apartment'));
    await tap(find.widgetWithText(ChoiceChip, '2+').first);
    await tap(find.widgetWithText(ChoiceChip, '1+').last);
    await tap(find.widgetWithText(ChoiceChip, 'Furnished'));
    expect(queries, hasLength(1));
    await tap(find.widgetWithText(FilledButton, 'Search'));
    expect(queries.last, {
      'limit': '20',
      'propertyType': 'apartment',
      'minBedrooms': '2',
      'minBathrooms': '1',
      'amenities': 'furnished',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters stay collapsed until requested at 320px and 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'ajerni_locale': 'en'});
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient(
          (request) async => http.Response(
            jsonEncode({
              'items': [_listing],
              'nextCursor': null,
            }),
            200,
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectedApiUrlProvider.overrideWithValue(_base),
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const AjerniApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Listing purpose'), findsNothing);
    expect(find.text('Clear filters'), findsNothing);
    final toggle = find.byTooltip('Filters').hitTestable();
    await tester.scrollUntilVisible(
      toggle,
      120,
      scrollable: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Listing purpose'), findsOneWidget);
    expect(find.text('Clear filters'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

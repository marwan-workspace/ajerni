import 'dart:convert';

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/core/widgets/ajerni_primitives.dart';
import 'package:ajerni_app/src/core/widgets/listing_skeleton.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:ajerni_app/src/features/listing/public_discovery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'https://api.ajerni.test/api/v1';

Widget _host(
  Widget child, {
  required Locale locale,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool disableAnimations = false,
  List<Override> overrides = const [],
}) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: brightness == Brightness.dark
        ? AppTheme.dark(locale)
        : AppTheme.build(locale),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: inner!,
    ),
    home: child,
  ),
);

void main() {
  test('splitBilingualTitle isolates locale text without mutating monolingual', () {
    const mixed = 'One bedroom near campus · Jubeiha · غرفة نوم قرب الجامعة';
    final en = splitBilingualTitle(mixed, const Locale('en'));
    expect(en.primary, 'One bedroom near campus · Jubeiha');
    expect(en.secondary, 'غرفة نوم قرب الجامعة');

    final ar = splitBilingualTitle(mixed, const Locale('ar'));
    expect(ar.primary, 'غرفة نوم قرب الجامعة');
    expect(ar.secondary, 'One bedroom near campus · Jubeiha');

    const mono = 'Verified fixture flat';
    final unchanged = splitBilingualTitle(mono, const Locale('en'));
    expect(unchanged.primary, mono);
    expect(unchanged.secondary, isNull);
  });

  testWidgets('map pin preserves exact 3-decimal JOD precision', (tester) async {
    const listing = PublicListing(
      id: 'pin-1',
      title: 'Amman apartment',
      city: 'Amman',
      neighborhood: 'Jubeiha',
      purpose: PublicListingPurpose.rent,
      monthlyRentJod: '245.000',
      mapPin: ListingMapPoint(3200, 3586),
    );
    await tester.pumpWidget(
      _host(
        const Scaffold(
          body: SizedBox(
            width: 340,
            height: 260,
            child: ListingAreaMap(listings: [listing]),
          ),
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('245.000'), findsOneWidget);
  });

  testWidgets('quick-filter chips apply typed queries and work at 320px/200% RTL dark', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final queries = <Map<String, String>>[];
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient((request) async {
          queries.add(request.url.queryParameters);
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'a1',
                  'title': 'One bedroom · Jubeiha · غرفة نوم',
                  'city': 'Amman',
                  'neighborhood': 'Jubeiha',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'amount': '245.000', 'currency': 'JOD'},
                  'amenities': ['furnished', 'elevator'],
                  'mapPin': {'latitudeE2': 3200, 'longitudeE2': 3586},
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
      _host(
        const PublicDiscoveryScreen(explore: true),
        locale: const Locale('ar'),
        brightness: Brightness.dark,
        textScale: 2,
        overrides: [
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('استكشف'), findsOneWidget);
    expect(find.text('خيارات أكثر'), findsOneWidget);
    expect(find.text('تصفية متقدمة'), findsOneWidget);

    final under400 = find.text('أقل من 400 د.أ');
    await tester.ensureVisible(under400);
    await tester.pumpAndSettle();
    await tester.tap(under400);
    await tester.pumpAndSettle();
    expect(queries.last['purpose'], 'rent');
    expect(queries.last['maxPriceJod'], '400');
    expect(tester.takeException(), isNull);
  });

  testWidgets('skeletons respect reduced motion without crashing in dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                ConnectedListingListSkeleton(),
                SizedBox(height: 16),
                ConnectedCardListSkeleton(),
              ],
            ),
          ),
        ),
        locale: const Locale('en'),
        brightness: Brightness.dark,
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(ConnectedListingCardSkeleton), findsNWidgets(3));
    expect(find.byType(ConnectedCardListSkeleton), findsOneWidget);
  });

  testWidgets('Home renders featured carousel and dynamic neighborhood chips', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final queries = <Map<String, String>>[];
    final repository = PublicListingsRepository(
      ConnectedApi(
        _base,
        MockClient((request) async {
          queries.add(request.url.queryParameters);
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'h1',
                  'title': 'Sunny flat · Jubeiha · شقة مشمسة',
                  'city': 'Amman',
                  'neighborhood': 'Jubeiha',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'amount': '245.000', 'currency': 'JOD'},
                  'amenities': ['furnished', 'elevator'],
                },
                {
                  'id': 'h2',
                  'title': 'Quiet apartment · Shmeisani · شقة هادئة',
                  'city': 'Amman',
                  'neighborhood': 'Shmeisani',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'amount': '340.000', 'currency': 'JOD'},
                  'amenities': ['parking', 'balcony'],
                },
              ],
              'nextCursor': null,
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );

    await tester.pumpWidget(
      _host(
        const PublicDiscoveryScreen(explore: false),
        locale: const Locale('en'),
        overrides: [
          publicListingsRepositoryProvider.overrideWithValue(repository),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Featured in Jordan'), findsOneWidget);
    expect(find.text('Browse by neighborhood'), findsOneWidget);

    final shmeisaniChip = find.widgetWithText(QuickFilterChip, 'Shmeisani');
    await tester.ensureVisible(shmeisaniChip);
    await tester.pumpAndSettle();
    await tester.tap(shmeisaniChip);
    await tester.pumpAndSettle();
    expect(queries.last['neighborhood'], 'Shmeisani');
  });
}

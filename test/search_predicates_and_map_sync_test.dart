import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/l10n/locale_controller.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FR-10 / AI-05 bilingual search predicates', () {
    test('extracts bedrooms, bathrooms, areaSqm, and propertyType in English', () {
      final s = interpretListingSearch(
        '3 bedroom apartment with 2 bathrooms over 120 sqm in Khalda for rent under 450 JOD',
      );
      expect(s.purpose, DiscoveryPurpose.rent);
      expect(s.neighborhood, 'Khalda');
      expect(s.propertyType, 'apartment');
      expect(s.minBedrooms, 3);
      expect(s.minBathrooms, 2);
      expect(s.minAreaSqm, 120);
      expect(s.maxAreaSqm, isNull);
      expect(s.max, '450');
      expect(s.issues, isEmpty);
    });

    test('extracts Arabic numerals, dual forms, and area ranges', () {
      final s = interpretListingSearch(
        'شقة للإيجار في عبدون غرفتين وحمامين بين ١٠٠ و ١٥٠ متر أقل من ٤٠٠ دينار',
      );
      expect(s.purpose, DiscoveryPurpose.rent);
      expect(s.neighborhood, 'Abdoun');
      expect(s.propertyType, 'apartment');
      expect(s.minBedrooms, 2);
      expect(s.minBathrooms, 2);
      expect(s.minAreaSqm, 100);
      expect(s.maxAreaSqm, 150);
      expect(s.max, '400');
      expect(s.issues, isEmpty);
    });

    test('handles mixed-language query without misreading area or rooms as JOD', () {
      final s = interpretListingSearch(
        'فيلا 4br in Dabouq 280 m2 under 900 JOD',
      );
      expect(s.propertyType, 'villa');
      expect(s.minBedrooms, 4);
      expect(s.neighborhood, 'Dabouq');
      expect(s.minAreaSqm, 280);
      expect(s.max, '900');
      expect(s.issues, isEmpty);
    });

    test('respects negation on property type and preserves manual filters', () {
      final s = interpretListingSearch(
        'rent in Amman not a studio 3 bedrooms 2 bathrooms 140 sqm',
      );
      expect(s.propertyType, isNull);
      expect(s.minBedrooms, 3);
      expect(s.minBathrooms, 2);
      expect(s.minAreaSqm, 140);

      const manual = PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        minBedrooms: 2,
        propertyType: 'duplex',
      );
      final filled = s.fillEmpty(manual);
      expect(filled.minBedrooms, 2);
      expect(filled.propertyType, 'duplex');
      expect(filled.minBathrooms, 2);
      expect(filled.minAreaSqm, 140);
    });

    test('validates bounds and serializes query parameters for API', () {
      const valid = PublicListingQuery(
        purpose: DiscoveryPurpose.rent,
        city: 'Amman',
        minBedrooms: 3,
        minBathrooms: 2,
        minAreaSqm: 110,
        maxAreaSqm: 180,
        propertyType: 'apartment',
      );
      expect(valid.isValid, isTrue);
      expect(valid.hasAreaFilters, isTrue);
      final params = valid.parameters(null);
      expect(params['minBedrooms'], '3');
      expect(params['minBathrooms'], '2');
      expect(params['minAreaSqm'], '110');
      expect(params['maxAreaSqm'], '180');
      expect(params['propertyType'], 'apartment');

      const invertedArea = PublicListingQuery(
        minAreaSqm: 200,
        maxAreaSqm: 100,
      );
      expect(invertedArea.isValid, isFalse);

      const badType = PublicListingQuery(propertyType: 'castle');
      expect(badType.isValid, isFalse);
    });
  });

  group('FR-07 map viewport-to-list synchronization', () {
    testWidgets('shows Search this map area when zoomed and snaps to even grid', (
      tester,
    ) async {
      ListingRadius? searched;
      const listing = PublicListing(
        id: '00dd7600-4452-4000-8000-000000000001',
        title: 'Khalda 3BR',
        city: 'Amman',
        purpose: PublicListingPurpose.rent,
        monthlyRentJod: '350.000',
        mapPin: ListingMapPoint(3198, 3586),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localeControllerProvider.overrideWith((_) => LocaleController()),
          ],
          child: MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [AppLocalizations.delegate],
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 320,
                child: ListingAreaMap(
                  listings: const [listing],
                  onSearchViewport: (area) => searched = area,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zoom in so viewport sync button appears
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      final button = find.text('Search this map area');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pump();

      expect(searched, isNotNull);
      expect(searched!.center.isInArea, isTrue);
      expect(searched!.center.latitudeE2.isEven, isTrue);
      expect(searched!.center.longitudeE2.isEven, isTrue);
      expect(searched!.km, inInclusiveRange(1, 100));
    });
  });
}

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PublicListing _listing(String id, int north) => PublicListing(
  id: id,
  title: id,
  city: 'Amman',
  neighborhood: 'Khalda',
  purpose: PublicListingPurpose.rent,
  monthlyRentJod: '345.125',
  mapPin: ListingMapPoint(north, 3584),
);

Widget _map(
  List<PublicListing> listings, {
  ValueChanged<ListingMapPoint>? select,
}) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 320,
        height: 220,
        child: ListingAreaMap(listings: listings, onSelectArea: select),
      ),
    ),
  ),
);

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('Amman label clears a nearby cluster at text scale $scale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _map([_listing('Sun', 3200), _listing('Moon', 3192)]),
      );
      await tester.pumpAndSettle();
      final marker = tester.getRect(find.byTooltip('2 listings in this area'));
      final city = tester.getRect(find.text('Amman'));
      expect(
        city.overlaps(marker),
        isFalse,
        reason: 'City $city overlaps marker $marker',
      );
      expect(
        tester.getRect(find.byType(ListingAreaMap)).contains(city.center),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Coincident markers remain selectable after zoom at 200% text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      _map([_listing('Sun', 3200), _listing('Moon', 3200)]),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zoom to Amman'));
    await tester.pumpAndSettle();
    final group = find.byTooltip('2 listings in this area');
    expect(tester.getSize(group).height, greaterThanOrEqualTo(48));
    await tester.tap(group);
    await tester.pumpAndSettle();
    expect(find.text('Sun'), findsOneWidget);
    expect(find.text('Moon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'A public pin opens locally with exact fils and a usable preview',
    (tester) async {
      await tester.pumpWidget(_map([_listing('Sun', 3200)]));
      await tester.pumpAndSettle();
      expect(find.textContaining('345.125'), findsOneWidget);
      expect(find.text('Khalda'), findsOneWidget);
      expect(find.byTooltip('Show Jordan'), findsOneWidget);
      await tester.tap(find.byTooltip('Sun'));
      await tester.pumpAndSettle();
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('\u2066345.125\u2069 JOD per month'), findsOneWidget);
    },
  );
  testWidgets(
    'Amman focus separates nearby listings and restores the national view',
    (tester) async {
      await tester.pumpWidget(
        _map([_listing('Sun', 3200), _listing('Moon', 3192)]),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('2 listings in this area'), findsOneWidget);
      await tester.tap(find.byTooltip('Zoom to Amman'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Sun'), findsOneWidget);
      expect(find.byTooltip('Moon'), findsOneWidget);
      await tester.tap(find.byTooltip('Show Jordan'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('2 listings in this area'), findsOneWidget);
    },
  );
  testWidgets('Off-grid and out-of-range data never creates a marker', (
    tester,
  ) async {
    await tester.pumpWidget(
      _map([_listing('Invalid', 3199), _listing('Out', 3456)]),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Invalid'), findsNothing);
    expect(find.byTooltip('Out'), findsNothing);
    expect(find.textContaining('345.125'), findsNothing);
  });
  testWidgets('The picker can focus Amman and still snaps to public grid', (
    tester,
  ) async {
    ListingMapPoint? selected;
    await tester.pumpWidget(_map([], select: (point) => selected = point));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zoom to Amman'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(find.byType(ListingAreaMap));
    expect(selected, isNotNull);
    expect(selected!.latitudeE2, inInclusiveRange(3194, 3196));
    expect(selected!.longitudeE2, inInclusiveRange(3590, 3592));
    expect(selected!.latitudeE2.isEven && selected!.longitudeE2.isEven, isTrue);
  });
}

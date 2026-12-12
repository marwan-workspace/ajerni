import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PublicListing rental(String id, ListingMapPoint? point) => PublicListing(
  id: id,
  title: id,
  city: 'Amman',
  purpose: PublicListingPurpose.rent,
  monthlyRentJod: '375.000',
  mapPin: point,
);

Widget map(
  List<PublicListing> listings, {
  ValueChanged<ListingMapPoint>? select,
}) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  home: Scaffold(
    body: Center(
      child: SizedBox.square(
        dimension: 320,
        child: ListingAreaMap(listings: listings, onSelectArea: select),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'adjacent Khalda pins share one accessible list and exclude unpinned rentals',
    (tester) async {
      await tester.pumpWidget(
        map([
          rental('Sunny', const ListingMapPoint(3200, 3584)),
          rental('Three bedrooms', const ListingMapPoint(3198, 3584)),
          rental('Distant', const ListingMapPoint(2952, 3500)),
          rental('List only', null),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Distant'), findsOneWidget);
      await tester.tap(find.byTooltip('2 listings in this area'));
      await tester.pumpAndSettle();
      expect(find.text('Sunny'), findsOneWidget);
      expect(find.text('Three bedrooms'), findsOneWidget);
      expect(find.text('List only'), findsNothing);
      expect(find.text('Distant'), findsNothing);
    },
  );

  testWidgets('zoom splits close pins without inflating their tap targets', (
    tester,
  ) async {
    await tester.pumpWidget(
      map([
        rental('North', const ListingMapPoint(3200, 3584)),
        rental('South', const ListingMapPoint(3180, 3584)),
      ]),
    );
    await tester.pumpAndSettle();
    final group = find.byTooltip('2 listings in this area');
    final position = tester.getCenter(group);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: position,
        scrollDelta: const Offset(0, -350),
      ),
    );
    await tester.pumpAndSettle();
    expect(group, findsNothing);
    expect(find.byTooltip('North'), findsOneWidget);
    await tester.tap(find.byTooltip('South'));
    await tester.pumpAndSettle();
    expect(find.text('South'), findsOneWidget);
    expect(find.text('North'), findsNothing);
  });

  testWidgets(
    'the area picker still rounds the tapped location to the public grid',
    (tester) async {
      ListingMapPoint? selection;
      await tester.pumpWidget(map([], select: (p) => selection = p));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListingAreaMap));
      expect(selection, const ListingMapPoint(3130, 3720));
    },
  );
}

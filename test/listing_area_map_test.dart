import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_area_map.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets(
      'zoomed neighborhood labels never overlap in ${locale.languageCode}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Center(
                child: SizedBox.square(
                  dimension: 360,
                  child: ListingAreaMap(
                    listings: [
                      rental('One', const ListingMapPoint(3202, 3586)),
                      rental('Two', const ListingMapPoint(3192, 3590)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final l10n = AppLocalizations(locale);
        final names = [
          for (final key in const [
            'mapDistrictAbdoun',
            'mapDistrictKhalda',
            'mapDistrictShmeisani',
            'mapDistrictJubeiha',
            'mapDistrictSweifieh',
            'mapDistrictJabalAmman',
            'mapDistrictDabouq',
          ])
            l10n.t(key),
        ];
        final position =
            tester.getTopLeft(find.byType(ListingAreaMap)) +
            const Offset(95, 131);
        var most = 0;
        for (var step = 0; step < 6; step++) {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: position,
              scrollDelta: Offset(0, step == 0 ? -420 : -80),
            ),
          );
          await tester.pumpAndSettle();
          final labels = [
            for (final name in names)
              for (final element in find.text(name).evaluate())
                tester.getRect(find.byWidget(element.widget)),
          ];
          if (labels.length > most) most = labels.length;
          for (var i = 0; i < labels.length; i++) {
            for (var j = i + 1; j < labels.length; j++) {
              expect(labels[i].overlaps(labels[j]), isFalse);
            }
          }
        }
        expect(most, greaterThan(2));
      },
    );
  }

  test('a label near the right edge moves left, and only then gives up', () {
    const size = Size(360, 360);
    const label = Size(40, 14);
    const point = Offset(336, 171);
    final moved = freeLabelPosition(point, label, size, const []);
    expect(moved, const Offset(290, 164));
    expect(
      freeLabelPosition(point, label, size, const [
        Rect.fromLTWH(0, 0, 360, 360),
      ]),
      isNull,
    );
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

import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/features/listing/public_listing_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _longTitle =
    'Spacious sunny apartment شقة واسعة ومشمسة مع إطلالة رائعة near Abdoun Circle';

PublicListing _listing({String title = 'Fixture flat', bool full = true}) =>
    PublicListing(
      id: 'synthetic-1',
      title: title,
      city: 'Amman',
      purpose: PublicListingPurpose.rent,
      neighborhood: full ? 'Jabal Amman' : null,
      monthlyRentJod: '350.250',
      amenities: full
          ? const ['parking', 'elevator', 'balcony', 'furnished']
          : const [],
    );

Widget _host(
  PublicListing listing, {
  required Locale locale,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) => ProviderScope(
  child: MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6E4F),
        brightness: brightness,
      ),
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: PublicListingCard(listing: listing),
      ),
    ),
  ),
);

void main() {
  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'renders long mixed title without overflow at 320px, 200% text '
        '(${locale.languageCode}, ${brightness.name})',
        (tester) async {
          tester.view.physicalSize = const Size(320, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            _host(
              _listing(title: _longTitle),
              locale: locale,
              brightness: brightness,
              textScale: 2,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(ListingCardCover), findsOneWidget);
          expect(find.byIcon(Icons.apartment_outlined), findsOneWidget);
          expect(find.textContaining('350.250'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('caps facts and omits empty sections', (tester) async {
    await tester.pumpWidget(_host(_listing(), locale: const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Parking'), findsOneWidget);
    expect(find.text('Balcony'), findsOneWidget);
    expect(find.text('Furnished'), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('Jabal Amman · Amman'), findsOneWidget);
    expect(find.byTooltip('Property details'), findsOneWidget);

    await tester.pumpWidget(
      _host(_listing(full: false), locale: const Locale('en')),
    );
    expect(find.text('Amman'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
    expect(find.byType(ListingFacts), findsNothing);
  });
}

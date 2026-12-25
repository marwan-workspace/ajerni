// The map: every home is reachable, homes that would overlap are grouped, and
// a move by hand offers to search the area on screen.
import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/providers/listing_filter.dart';
import 'package:ajerni_app/src/core/theme/app_theme.dart';
import 'package:ajerni_app/src/data/mock/mock_listings.dart';
import 'package:ajerni_app/src/data/models/listing.dart';
import 'package:ajerni_app/src/features/home/listings_map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Future<void> _open(WidgetTester tester, List<Listing> homes, ValueChanged<MapArea?> onArea, {String language = 'en'}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: ListingsMapView(listings: homes, onAreaChanged: onArea)),
      ),
      GoRoute(path: '/details/:id', builder: (_, state) => Text('details ${state.pathParameters['id']}')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      theme: AppTheme.build(Locale(language)),
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('a price opens its home', (tester) async {
    final home = mockListings.first;
    await _open(tester, [home], (_) {});
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    await tester.tap(find.text('${home.priceJod} JOD'));
    await tester.pumpAndSettle();
    expect(find.text('details ${home.id}'), findsOneWidget);
  });

  testWidgets('homes that share a pin open as a list', (tester) async {
    final home = mockListings.first;
    final homes = [home, home, home];
    await _open(tester, homes, (_) {}, language: 'ar');
    expect(find.textContaining('دينار'), findsNothing);
    await tester.tap(find.textContaining('3'));
    await tester.pumpAndSettle();
    expect(find.text('${home.priceJod} دينار'), findsNWidgets(3));
    await tester.tap(find.text('${home.priceJod} دينار').first);
    await tester.pumpAndSettle();
    expect(find.text('details ${home.id}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moving the map by hand offers to search there', (tester) async {
    MapArea? area;
    await _open(tester, mockListings, (value) => area = value);
    expect(find.byIcon(Icons.search), findsNothing);
    await tester.drag(find.byType(FlutterMap), const Offset(0, -120));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    expect(area!.north, greaterThan(area!.south));
    expect(area!.east, greaterThan(area!.west));
  });
}

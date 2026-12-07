import 'dart:convert';

import 'package:ajerni_app/src/app.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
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

void main() {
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
      false,
    );
  });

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
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.text('Public fixture description'), findsOneWidget);
      expect(find.text('Private fixture address'), findsNothing);
      expect(paths, ['/api/v1/properties', '/api/v1/properties/$_id']);
    },
  );
}

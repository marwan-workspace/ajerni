import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_account_config.dart';
import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/marketplace_owner_listing_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _key = 'sb_publishable_fixture';

Future<({OwnerListingRepository repo, List<http.Request> requests})> _signedInRepo(
  Future<http.Response> Function(http.Request request) handler,
) async {
  final requests = <http.Request>[];
  final client = MockClient((request) async {
    requests.add(request);
    if (request.url.path == '/auth/v1/token') {
      return http.Response(
        jsonEncode({'access_token': 'tok', 'refresh_token': 'ref', 'expires_in': 3600}),
        200,
      );
    }
    if (request.url.path == '/api/v1/profiles/me') {
      return http.Response(
        jsonEncode({'id': 'owner-1', 'full_name': 'Test Owner', 'role': 'lessor', 'is_verified': true}),
        200,
      );
    }
    return handler(request);
  });
  final account = ConnectedAccountRepository(
    ConnectedApi('https://api.ajerni.test/api/v1', client),
    ConnectedApi('https://auth.ajerni.test', client),
    _key,
  );
  await account.signIn('owner@example.test', 'pw');
  requests.clear();
  return (repo: OwnerListingRepository(account), requests: requests);
}

void main() {
  test('parseArabicInt accepts Western, Arabic-Indic and Persian digits', () {
    expect(parseArabicInt('350'), 350);
    expect(parseArabicInt('  ٤٢٥ '), 425);
    expect(parseArabicInt('۱۲۰'), 120);
    expect(parseArabicInt(''), isNull);
    expect(parseArabicInt('   '), isNull);
    expect(parseArabicInt('abc'), isNull);
  });

  test('OwnerDraft validates bounds and trims rental payload', () {
    final json = const OwnerDraft(
      title: '  Bright two-bedroom  ',
      city: ' Amman ',
      addressLine: ' Building 4, Abdoun ',
      description: '   ',
      priceJod: 450,
    ).toJson();
    expect(json, {
      'title': 'Bright two-bedroom',
      'city': 'Amman',
      'addressLine': 'Building 4, Abdoun',
      'description': null,
      'listingPurpose': 'rent',
      'monthlyRentJod': '450',
      'salePriceJod': null,
    });

    expect(
      () => const OwnerDraft(title: '   ', city: 'Amman', addressLine: 'St 1', priceJod: 300).toJson(),
      throwsFormatException,
    );
    expect(
      () => const OwnerDraft(title: 'Home', city: 'Amman', addressLine: 'St 1', priceJod: -1).toJson(),
      throwsFormatException,
    );
  });

  test('OwnedSpecs enforces backend range bounds while permitting null clears', () {
    expect(const OwnedSpecs().toJson(), {
      'bedrooms': null,
      'bathrooms': null,
      'areaSqm': null,
      'propertyType': null,
    });
    expect(
      const OwnedSpecs(bedrooms: 2, bathrooms: 1, areaSqm: 110, propertyType: 'apartment').toJson(),
      {'bedrooms': 2, 'bathrooms': 1, 'areaSqm': 110, 'propertyType': 'apartment'},
    );
    expect(() => const OwnedSpecs(areaSqm: 9).toJson(), throwsFormatException);
    expect(() => const OwnedSpecs(areaSqm: 10001).toJson(), throwsFormatException);
    expect(() => const OwnedSpecs(bedrooms: 21).toJson(), throwsFormatException);
  });

  test('OwnedListing maps lifecycle capabilities by status', () {
    final api = ConnectedApi('https://api.ajerni.test/api/v1', MockClient((_) async => http.Response('', 200)));
    OwnedListing withStatus(String status, {String? coverPhotoId}) => OwnedListing.fromJson({
      'id': 'p-1',
      'title': 'Flat',
      'description': null,
      'city': 'Amman',
      'addressLine': 'Private street 1',
      'status': status,
      'monthlyRent': {'amount': '350.000', 'currency': 'JOD'},
      'bedrooms': 2,
      'bathrooms': 1,
      'areaSqm': 95,
      'propertyType': 'apartment',
      'coverPhotoId': ?coverPhotoId,
    });

    final draft = withStatus('draft', coverPhotoId: 'photo-1');
    expect(draft.priceJod, 350);
    expect(draft.canPublish, isTrue);
    expect(draft.canArchive, isTrue);
    expect(draft.canMarkRented, isFalse);
    expect(draft.publicCoverPhotoUrl(api), isNull);

    final available = withStatus('available', coverPhotoId: 'photo-1');
    expect(available.canPublish, isFalse);
    expect(available.canArchive, isTrue);
    expect(available.canMarkRented, isFalse);
    expect(
      available.publicCoverPhotoUrl(api),
      'https://api.ajerni.test/api/v1/properties/p-1/photos/photo-1/content',
    );

    final reserved = withStatus('reserved');
    expect(reserved.canPublish, isFalse);
    expect(reserved.canArchive, isFalse);
    expect(reserved.canMarkRented, isTrue);

    final archived = withStatus('archived');
    expect(archived.canPublish, isFalse);
    expect(archived.canArchive, isFalse);
    expect(archived.canMarkRented, isFalse);
  });

  test('OwnerListingRepository sends expected routes, status filters, and checks 204', () async {
    final s = await _signedInRepo((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path == '/api/v1/properties/mine') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'p-1',
                'title': 'Draft home',
                'city': 'Amman',
                'addressLine': 'St 9',
                'status': 'draft',
                'monthlyRent': {'amount': '400.000', 'currency': 'JOD'},
              },
            ],
            'nextCursor': 'cursor-2',
          }),
          200,
        );
      }
      if (request.method == 'POST' && path == '/api/v1/properties') {
        return http.Response(jsonEncode({'id': 'p-new'}), 201);
      }
      if (request.method == 'PUT' && path == '/api/v1/properties/drafts/p-new') {
        return http.Response(jsonEncode({'id': 'p-new'}), 200);
      }
      if (request.method == 'PUT' && path == '/api/v1/properties/mine/p-new/specs') {
        return http.Response('', 204);
      }
      if (request.method == 'GET' && path == '/api/v1/properties/mine/p-new/specs') {
        return http.Response(
          jsonEncode({'bedrooms': 3, 'bathrooms': 2, 'areaSqm': 140, 'propertyType': 'apartment'}),
          200,
        );
      }
      if (request.method == 'POST' && path == '/api/v1/properties/drafts/p-new/publish') {
        return http.Response('', 204);
      }
      if (request.method == 'POST' && path == '/api/v1/properties/mine/p-new/archive') {
        return http.Response('{}', 403);
      }
      return http.Response('{}', 404);
    });

    final page = await s.repo.list(status: OwnerListingStatus.draft, cursor: 'c-1');
    expect(page.items, hasLength(1));
    expect(page.nextCursor, 'cursor-2');
    expect(s.requests.last.url.queryParameters, {'limit': '20', 'cursor': 'c-1', 'status': 'draft'});

    const draft = OwnerDraft(title: 'New', city: 'Amman', addressLine: 'St 2', priceJod: 375);
    final id = await s.repo.create(draft);
    expect(id, 'p-new');

    await s.repo.update(id, draft);
    await s.repo.saveSpecs(id, const OwnedSpecs(bedrooms: 3, bathrooms: 2, areaSqm: 140, propertyType: 'apartment'));
    final specs = await s.repo.readSpecs(id);
    expect(specs.bedrooms, 3);
    expect(specs.areaSqm, 140);

    await s.repo.publish(id);
    await expectLater(
      s.repo.archive(id),
      throwsA(isA<ConnectedApiException>().having((e) => e.status, 'status', 403)),
    );
  });
}

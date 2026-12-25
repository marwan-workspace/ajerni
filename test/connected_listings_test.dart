import 'dart:convert';

import 'package:ajerni_app/src/data/repositories/connected_api.dart';
import 'package:ajerni_app/src/data/repositories/connected_listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('a demo listing keeps both languages and parses area and bedrooms', () {
    final listing = listingFromBackend({
      'id': '00dd7600-4452-4000-8000-000000000004',
      'title': '[Demo] Two bedrooms on a quiet street · Shmeisani · غرفتا نوم في شارع هادئ',
      'description': 'Synthetic rental · 115 m² · شقة تجريبية للإيجار',
      'city': 'Amman',
      'listingPurpose': 'rent',
      'monthlyRent': {'amount': '420.000', 'currency': 'JOD'},
      'salePrice': null,
      'neighborhood': 'Shmeisani',
      'amenities': ['elevator', 'parking'],
      'coverPhotoId': 'photo-123',
    }, photoUrlBuilder: (id, photoId) => 'https://api.ajerni.test/api/v1/properties/$id/photos/$photoId/content')!;
    expect(listing.titleEn, 'Two bedrooms on a quiet street');
    expect(listing.titleAr, 'غرفتا نوم في شارع هادئ');
    expect(listing.priceJod, 420);
    expect(listing.beds, 2);
    expect(listing.areaSqm, 115);
    expect(listing.areaEn, 'Shmeisani');
    expect(listing.cityAr, 'عمّان');
    expect(listing.amenityKeys, ['elevator', 'parking']);
    expect(listing.rating, 0);
    expect(
      listing.photoUrl,
      'https://api.ajerni.test/api/v1/properties/00dd7600-4452-4000-8000-000000000004/photos/photo-123/content',
    );
  });

  test('a bare listing maps without inventing details', () {
    final listing = listingFromBackend({
      'id': '7fe59065-f5cc-464d-9102-6f3a13506069',
      'title': 'GP1 Rainbow Street apartment',
      'description': null,
      'city': 'Amman',
      'listingPurpose': 'rent',
      'monthlyRent': {'amount': '350.000', 'currency': 'JOD'},
      'salePrice': null,
    })!;
    expect(listing.titleEn, 'GP1 Rainbow Street apartment');
    expect(listing.titleAr, 'GP1 Rainbow Street apartment');
    expect(listing.beds, 0);
    expect(listing.baths, 0);
    expect(listing.areaSqm, 0);
    expect(listing.verifiedTitle, isFalse);
    expect(listing.photoUrl, isNull);
    expect(listing.locationLineFor(false), 'Amman');
    expect(listing.locationLineFor(true), 'عمّان');
  });

  test('a sale-only listing is shown as a home for sale', () {
    final listing = listingFromBackend({
        'id': 'x',
        'title': 'For sale',
        'city': 'Amman',
        'listingPurpose': 'sale',
        'monthlyRent': null,
        'salePrice': {'amount': '90000.000', 'currency': 'JOD'},
    })!;
    expect(listing.forSale, isTrue);
    expect(listing.priceJod, 90000);
  });

  test('ConnectedListingRepository maps coverPhotoId and orders gallery URLs', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/properties') {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'items': [
                {
                  'id': 'prop-1',
                  'title': 'Sunny flat · Abdoun · شقة مشمسة',
                  'city': 'Amman',
                  'listingPurpose': 'rent',
                  'monthlyRent': {'amount': '400.000', 'currency': 'JOD'},
                  'salePrice': null,
                  'coverPhotoId': 'cover-1',
                },
              ],
              'nextCursor': null,
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path == '/api/v1/properties/prop-1/photos') {
        return http.Response(
          jsonEncode({
            'items': [
              {'id': 'photo-b', 'position': 2},
              {'id': 'photo-a', 'position': 0},
              {'id': 'photo-c', 'position': 1},
            ],
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });

    final repo = ConnectedListingRepository(
      ConnectedApi('https://api.ajerni.test/api/v1', client),
      MockListingRepository(),
    );

    final listings = await repo.getListings();
    expect(listings, hasLength(1));
    expect(
      listings.first.photoUrl,
      'https://api.ajerni.test/api/v1/properties/prop-1/photos/cover-1/content',
    );

    final gallery = await repo.getListingPhotoUrls('prop-1');
    expect(gallery, [
      'https://api.ajerni.test/api/v1/properties/prop-1/photos/photo-a/content',
      'https://api.ajerni.test/api/v1/properties/prop-1/photos/photo-c/content',
      'https://api.ajerni.test/api/v1/properties/prop-1/photos/photo-b/content',
    ]);

    expect(await repo.getListingPhotoUrls('missing'), isEmpty);
  });
}

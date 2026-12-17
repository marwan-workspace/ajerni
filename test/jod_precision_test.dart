import 'package:ajerni_app/src/data/repositories/owner_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/public_listings_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bilingual listing amounts preserve fils and the optional cover', () {
    const draft = OwnerDraft(
      title: 'Apartment',
      city: 'Amman',
      address: 'Synthetic',
      purpose: PublicListingPurpose.both,
      rent: '٣٥٠٫٢٥١',
      sale: '999999999999.999',
    );
    expect(draft.toJson()['monthlyRentJod'], '350.251');
    expect(draft.toJson()['salePriceJod'], '999999999999.999');
    final listing = PublicListing.fromJson({
      'id': 'test',
      'title': 'Apartment',
      'city': 'Amman',
      'listingPurpose': 'rent',
      'coverPhotoId': 'cover',
      'monthlyRent': {'currency': 'JOD', 'amount': '350.251'},
    });
    expect(listing.coverPhotoId, 'cover');
    expect(listing.monthlyRentJod, '350.251');
  });

  test('bounds compare exact fils including the maximum sale price', () {
    const query = PublicListingQuery(
      purpose: DiscoveryPurpose.rent,
      min: '0.001',
      max: '0.001',
    );
    expect(query.isValid, isTrue);
    expect(query.filterParameters['maxPriceJod'], '0.001');
    expect(
      const PublicListingQuery(
        purpose: DiscoveryPurpose.sale,
        min: '999999999999.999',
        max: '999999999999.998',
      ).isValid,
      isFalse,
    );
  });

  test('offer and revision terms require a positive whole number of fils', () {
    Map<String, Object?> terms(String rent) =>
        RentalOfferTerms(monthlyRent: rent, startsOn: DateTime(2027)).toJson();
    expect(terms('٠٫٠٠١')['monthlyRentJod'], '0.001');
    expect(terms('350.259')['monthlyRentJod'], '350.259');
    for (final invalid in ['0.000', '1.0001', '1e3', '-1', '10000000000']) {
      expect(() => terms(invalid), throwsFormatException);
    }
  });
}

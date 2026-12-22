import 'package:ajerni_app/src/core/providers/listing_filter.dart';
import 'package:ajerni_app/src/data/models/listing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Listing _listing(String id, {String area = 'Abdoun', int price = 500, int size = 100, int lease = 12}) => Listing(
  id: id,
  ownerId: '',
  ownerName: '',
  ownerInitials: '',
  ownerVerified: false,
  titleEn: 'Flat $id',
  titleAr: 'شقة $id',
  areaEn: area,
  areaAr: area,
  cityEn: 'Amman',
  cityAr: 'عمّان',
  priceJod: price,
  minPriceJod: price,
  beds: 2,
  baths: 1,
  areaSqm: size,
  verifiedTitle: false,
  descriptionEn: '',
  descriptionAr: '',
  amenityKeys: const [],
  leaseDurationMonths: lease,
  paymentScheduleKey: 'monthly',
  utilitiesKey: 'tenant',
);

void main() {
  final all = [
    _listing('a', area: 'Abdoun', price: 680, size: 150),
    _listing('b', area: 'Khalda', price: 375, size: 120),
    _listing('c', area: 'Jubeiha', price: 245, size: 0, lease: 6),
  ];

  test('an untouched filter hides nothing', () {
    const filter = ListingFilter();
    expect(filter.isActive, isFalse);
    expect(filter.apply(all), hasLength(3));
  });

  test('text matches area or city, ignoring case', () {
    expect(const ListingFilter(query: 'abdoun').apply(all).single.id, 'a');
    expect(const ListingFilter(query: 'AMMAN').apply(all), hasLength(3));
    expect(const ListingFilter(query: 'nowhere').apply(all), isEmpty);
  });

  test('price and lease filters narrow the list', () {
    expect(const ListingFilter(price: RangeValues(300, 700)).apply(all).map((l) => l.id), ['a', 'b']);
    expect(const ListingFilter(leaseMonths: 6).apply(all).single.id, 'c');
  });

  test('a size filter excludes listings whose size is unknown', () {
    final result = const ListingFilter(size: RangeValues(30, 400)).apply(all);
    expect(result.map((l) => l.id), ['a', 'b']);
  });

  test('copyWith can clear a single filter', () {
    final filter = const ListingFilter(query: 'x', price: RangeValues(1, 2)).copyWith(clearPrice: true);
    expect(filter.price, isNull);
    expect(filter.query, 'x');
  });
}

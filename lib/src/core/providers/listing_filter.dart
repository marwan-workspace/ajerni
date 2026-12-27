import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/listing.dart';
import '../geo/listing_geo.dart';
import '../geo/place_names.dart';
import 'repository_providers.dart';
import 'auth_controller.dart';

/// The part of the map someone chose to search in.
typedef MapArea = ({double south, double west, double north, double east});

/// What the tenant narrowed Home down to. Every field is optional: a filter
/// that was never touched does not hide anything.
class ListingFilter {
  const ListingFilter({
    this.query = '',
    this.price,
    this.size,
    this.leaseMonths,
    this.propertyType,
    this.minBedrooms,
    this.minBathrooms,
    this.amenities,
    this.radiusCenter,
    this.radiusKm,
    this.mapArea,
  });

  final String query;
  final RangeValues? price;
  final RangeValues? size;
  final int? leaseMonths;
  final String? propertyType;
  final int? minBedrooms;
  final int? minBathrooms;
  final Set<String>? amenities;

  /// Radius search: listings farther than [radiusKm] from [radiusCenter] are
  /// hidden. Both must be set together.
  final (double, double)? radiusCenter;
  final double? radiusKm;

  /// Set by "Search this area" on the map.
  final MapArea? mapArea;

  bool get isActive =>
      query.trim().isNotEmpty ||
      price != null ||
      size != null ||
      leaseMonths != null ||
      propertyType != null ||
      minBedrooms != null ||
      minBathrooms != null ||
      (amenities?.isNotEmpty ?? false) ||
      (radiusCenter != null && radiusKm != null) ||
      mapArea != null;

  ListingFilter copyWith({
    String? query,
    RangeValues? price,
    RangeValues? size,
    int? leaseMonths,
    String? propertyType,
    int? minBedrooms,
    int? minBathrooms,
    Set<String>? amenities,
    (double, double)? radiusCenter,
    double? radiusKm,
    MapArea? mapArea,
    bool clearPrice = false,
    bool clearSize = false,
    bool clearLease = false,
    bool clearPropertyType = false,
    bool clearMinBedrooms = false,
    bool clearMinBathrooms = false,
    bool clearAmenities = false,
    bool clearRadius = false,
    bool clearMapArea = false,
  }) => ListingFilter(
    query: query ?? this.query,
    price: clearPrice ? null : price ?? this.price,
    size: clearSize ? null : size ?? this.size,
    leaseMonths: clearLease ? null : leaseMonths ?? this.leaseMonths,
    propertyType: clearPropertyType ? null : propertyType ?? this.propertyType,
    minBedrooms: clearMinBedrooms ? null : minBedrooms ?? this.minBedrooms,
    minBathrooms: clearMinBathrooms ? null : minBathrooms ?? this.minBathrooms,
    amenities: clearAmenities ? null : amenities ?? this.amenities,
    radiusCenter: clearRadius ? null : radiusCenter ?? this.radiusCenter,
    radiusKm: clearRadius ? null : radiusKm ?? this.radiusKm,
    mapArea: clearMapArea ? null : mapArea ?? this.mapArea,
  );

  bool matches(Listing l) {
    if (query.trim().isNotEmpty) {
      final haystack = [l.titleEn, l.titleAr, l.areaEn, l.areaAr, l.cityEn, l.cityAr].join(' ').toLowerCase();
      if (!placeSpellings(query).any(haystack.contains)) return false;
    }
    final p = price;
    if (p != null && (l.priceJod < p.start || l.priceJod > p.end)) return false;
    final s = size;
    // A listing with no known size cannot satisfy a size filter.
    if (s != null && (l.areaSqm <= 0 || l.areaSqm < s.start || l.areaSqm > s.end)) return false;
    if (leaseMonths != null && l.leaseDurationMonths != leaseMonths) return false;
    if (propertyType != null && l.propertyType != propertyType) return false;
    if (minBedrooms != null && l.beds < minBedrooms!) return false;
    if (minBathrooms != null && l.baths < minBathrooms!) return false;
    final a = amenities;
    if (a != null && a.isNotEmpty && !a.every(l.amenityKeys.contains)) return false;
    final center = radiusCenter;
    final km = radiusKm;
    if (center != null && km != null) {
      final (lat, lng) = center;
      if ((listingDistanceKm(l, lat, lng) ?? double.infinity) > km) return false;
    }
    final area = mapArea;
    if (area != null) {
      final place = listingCoordinates(l);
      if (place == null) return false;
      final (lat, lng) = place;
      if (lat < area.south || lat > area.north || lng < area.west || lng > area.east) return false;
    }
    return true;
  }

  List<Listing> apply(List<Listing> listings) => listings.where(matches).toList();
}

final listingFilterProvider = StateProvider<ListingFilter>((ref) {
  // Searches can contain a private budget, including after reopening a saved search.
  ref.watch(authControllerProvider.select((user) => user.id));
  return const ListingFilter();
});

/// All listings with the current filter applied.
final filteredListingsProvider = Provider<AsyncValue<List<Listing>>>((ref) {
  final filter = ref.watch(listingFilterProvider);
  return ref.watch(listingsProvider).whenData(filter.apply);
});

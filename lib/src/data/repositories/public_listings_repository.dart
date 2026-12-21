import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_api.dart';
import 'jod.dart';

enum PublicListingPurpose { rent, sale, both }

const listingAmenities = <String>[
  'parking',
  'elevator',
  'furnished',
  'balcony',
  'air_conditioning',
];

const listingPropertyTypes = <String>[
  'apartment',
  'studio',
  'villa',
  'house',
  'duplex',
  'penthouse',
  'office',
  'commercial',
];

class ListingMapPoint {
  const ListingMapPoint(this.latitudeE2, this.longitudeE2);

  final int latitudeE2;
  final int longitudeE2;
  double get latitude => latitudeE2 / 100;
  double get longitude => longitudeE2 / 100;

  bool get isInArea =>
      latitudeE2 >= 2900 &&
      latitudeE2 <= 3360 &&
      longitudeE2 >= 3480 &&
      longitudeE2 <= 3960;

  @override
  bool operator ==(Object other) =>
      other is ListingMapPoint &&
      latitudeE2 == other.latitudeE2 &&
      longitudeE2 == other.longitudeE2;

  @override
  int get hashCode => Object.hash(latitudeE2, longitudeE2);
}

class ListingRadius {
  const ListingRadius(this.center, this.km);
  final ListingMapPoint center;
  final int km;
}

class PublicListing {
  const PublicListing({
    required this.id,
    required this.title,
    required this.city,
    required this.purpose,
    this.description,
    this.monthlyRentJod,
    this.salePriceJod,
    this.neighborhood,
    this.amenities = const [],
    this.mapPin,
    this.coverPhotoId,
    this.bedrooms,
    this.bathrooms,
    this.areaSqm,
    this.propertyType,
  });

  factory PublicListing.fromJson(Map<String, dynamic> json) => PublicListing(
    id: json['id'] as String,
    title: json['title'] as String,
    city: json['city'] as String,
    purpose: PublicListingPurpose.values.byName(
      json['listingPurpose'] as String,
    ),
    description: json['description'] as String?,
    coverPhotoId: json['coverPhotoId'] as String?,
    monthlyRentJod: _jod(json['monthlyRent']),
    salePriceJod: _jod(json['salePrice']),
    neighborhood: json['neighborhood'] as String?,
    amenities:
        (json['amenities'] as List<dynamic>?)?.cast<String>() ?? const [],
    mapPin: json['mapPin'] is Map<String, dynamic>
        ? ListingMapPoint(
            (json['mapPin'] as Map<String, dynamic>)['latitudeE2'] as int,
            (json['mapPin'] as Map<String, dynamic>)['longitudeE2'] as int,
          )
        : null,
    bedrooms: json['bedrooms'] as int?,
    bathrooms: json['bathrooms'] as int?,
    areaSqm: json['areaSqm'] as int?,
    propertyType: json['propertyType'] as String?,
  );

  final String id;
  final String title;
  final String city;
  final PublicListingPurpose purpose;
  final String? description;
  final String? monthlyRentJod;
  final String? salePriceJod;
  final String? neighborhood;
  final List<String> amenities;
  final ListingMapPoint? mapPin;
  final int? bedrooms;
  final int? bathrooms;
  final int? areaSqm;
  final String? propertyType;

  bool get hasPublicPin {
    final point = mapPin;
    return point != null &&
        point.isInArea &&
        point.latitudeE2.isEven &&
        point.longitudeE2.isEven;
  }

  final String? coverPhotoId;

  static String? _jod(Object? value) {
    if (value == null) return null;
    if (value is! Map<String, dynamic> ||
        value['currency'] != 'JOD' ||
        value['amount'] is! String) {
      throw const FormatException('Unexpected listing price');
    }
    return value['amount'] as String;
  }
}

enum DiscoveryPurpose { all, rent, sale }

class PublicListingQuery {
  const PublicListingQuery({
    this.purpose = DiscoveryPurpose.all,
    this.city = '',
    this.min = '',
    this.max = '',
    this.neighborhood = '',
    this.amenities = const {},
    this.radius,
    this.minBedrooms,
    this.minBathrooms,
    this.minAreaSqm,
    this.maxAreaSqm,
    this.propertyType,
  });

  final DiscoveryPurpose purpose;
  final String city;
  final String min;
  final String max;
  final String neighborhood;
  final Set<String> amenities;
  final ListingRadius? radius;
  final int? minBedrooms;
  final int? minBathrooms;
  final int? minAreaSqm;
  final int? maxAreaSqm;
  final String? propertyType;

  bool get hasAreaFilters =>
      neighborhood.isNotEmpty ||
      amenities.isNotEmpty ||
      radius != null ||
      minBedrooms != null ||
      minBathrooms != null ||
      minAreaSqm != null ||
      maxAreaSqm != null ||
      propertyType != null;

  bool get isValid {
    if (city.length > 100 ||
        neighborhood.runes.length > 80 ||
        !amenities.every(listingAmenities.contains) ||
        (radius != null &&
            (!radius!.center.isInArea || radius!.km < 1 || radius!.km > 100)) ||
        (minBedrooms != null && (minBedrooms! < 0 || minBedrooms! > 20)) ||
        (minBathrooms != null && (minBathrooms! < 0 || minBathrooms! > 20)) ||
        (minAreaSqm != null && (minAreaSqm! < 10 || minAreaSqm! > 10000)) ||
        (maxAreaSqm != null && (maxAreaSqm! < 10 || maxAreaSqm! > 10000)) ||
        (minAreaSqm != null &&
            maxAreaSqm != null &&
            minAreaSqm! > maxAreaSqm!) ||
        (propertyType != null && !listingPropertyTypes.contains(propertyType)) ||
        (purpose == DiscoveryPurpose.all &&
            (min.isNotEmpty || max.isNotEmpty))) {
      return false;
    }
    final lower = min.isEmpty ? 0 : parseJodFils(min, allowSalePrice: true);
    final upper = max.isEmpty ? null : parseJodFils(max, allowSalePrice: true);
    return lower != null && (max.isEmpty || (upper != null && lower <= upper));
  }

  Map<String, String> get filterParameters => {
    if (city.isNotEmpty) 'city': city,
    if (purpose != DiscoveryPurpose.all) 'purpose': purpose.name,
    if (min.isNotEmpty) 'minPriceJod': min,
    if (max.isNotEmpty) 'maxPriceJod': max,
  };

  Map<String, String> parameters(String? cursor) => {
    'limit': '20',
    'cursor': ?cursor,
    ...filterParameters,
    if (neighborhood.isNotEmpty) 'neighborhood': neighborhood,
    if (amenities.isNotEmpty) 'amenities': amenities.join(','),
    if (radius case final value?) ...{
      'centerLatitudeE2': '${value.center.latitudeE2}',
      'centerLongitudeE2': '${value.center.longitudeE2}',
      'radiusKm': '${value.km}',
    },
    if (minBedrooms != null) 'minBedrooms': '$minBedrooms',
    if (minBathrooms != null) 'minBathrooms': '$minBathrooms',
    if (minAreaSqm != null) 'minAreaSqm': '$minAreaSqm',
    if (maxAreaSqm != null) 'maxAreaSqm': '$maxAreaSqm',
    'propertyType': ?propertyType,
  };
}

class PublicListingPage {
  const PublicListingPage(this.items, this.nextCursor);
  final List<PublicListing> items;
  final String? nextCursor;

  factory PublicListingPage.fromJson(Map<String, dynamic> json) =>
      PublicListingPage(
        (json['items'] as List<dynamic>)
            .map((item) => PublicListing.fromJson(item as Map<String, dynamic>))
            .toList(growable: false),
        json['nextCursor'] as String?,
      );
}

class PublicListingsRepository {
  const PublicListingsRepository(this._api);
  final ConnectedApi _api;

  Future<PublicListingPage> browse(
    PublicListingQuery filters, {
    String? cursor,
  }) async {
    final response = await _api.send('GET', [
      'properties',
    ], query: filters.parameters(cursor));
    return PublicListingPage.fromJson(readApiObject(response));
  }

  Future<PublicListing?> find(String id) async {
    final response = await _api.send('GET', ['properties', id]);
    if (response.statusCode == 404) return null;
    return PublicListing.fromJson(readApiObject(response));
  }
}

final publicListingsRepositoryProvider = Provider<PublicListingsRepository>(
  (ref) => PublicListingsRepository(ref.watch(connectedApiProvider)),
);

final publicListingProvider = FutureProvider.autoDispose
    .family<PublicListing?, String>(
      (ref, id) => ref.watch(publicListingsRepositoryProvider).find(id),
    );

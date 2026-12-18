import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'public_listings_repository.dart';

class OwnedListingDiscovery {
  const OwnedListingDiscovery({
    required this.neighborhood,
    required this.amenities,
    this.pin,
  });

  factory OwnedListingDiscovery.fromJson(Map<String, dynamic> data) {
    final latitude = data['latitudeE2'] as int?;
    final longitude = data['longitudeE2'] as int?;
    return OwnedListingDiscovery(
      neighborhood: data['neighborhood'] as String? ?? '',
      amenities: (data['amenities'] as List).cast<String>().toSet(),
      pin: latitude == null || longitude == null
          ? null
          : ListingMapPoint(latitude, longitude),
    );
  }

  final String neighborhood;
  final Set<String> amenities;
  final ListingMapPoint? pin;

  Map<String, Object?> toJson() => {
    'neighborhood': neighborhood.trim(),
    'amenities': amenities.toList(),
    'latitudeE2': pin?.latitudeE2,
    'longitudeE2': pin?.longitudeE2,
  };
}

class OwnedListingSpecs {
  const OwnedListingSpecs({
    this.bedrooms,
    this.bathrooms,
    this.areaSqm,
    this.propertyType,
  });

  factory OwnedListingSpecs.fromJson(Map<String, dynamic> data) =>
      OwnedListingSpecs(
        bedrooms: data['bedrooms'] as int?,
        bathrooms: data['bathrooms'] as int?,
        areaSqm: data['areaSqm'] as int?,
        propertyType: data['propertyType'] as String?,
      );

  final int? bedrooms;
  final int? bathrooms;
  final int? areaSqm;
  final String? propertyType;

  bool get hasAny =>
      bedrooms != null ||
      bathrooms != null ||
      areaSqm != null ||
      propertyType != null;

  bool get isValid =>
      (bedrooms == null || (bedrooms! >= 0 && bedrooms! <= 20)) &&
      (bathrooms == null || (bathrooms! >= 0 && bathrooms! <= 20)) &&
      (areaSqm == null || (areaSqm! >= 10 && areaSqm! <= 10000)) &&
      (propertyType == null || listingPropertyTypes.contains(propertyType));

  static String normalizeDigits(String raw) =>
      raw.trim().replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (match) {
        return ('٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'.indexOf(match[0]!) % 10).toString();
      });

  /// Returns `null` for blank input, `-1` for unparseable input (which fails
  /// [isValid]), or the parsed integer.
  static int? parseOptionalInt(String raw) {
    final normalized = normalizeDigits(raw);
    if (normalized.isEmpty) return null;
    return int.tryParse(normalized) ?? -1;
  }

  Map<String, Object?> toJson() {
    if (!isValid) throw const FormatException('Invalid listing specifications');
    return {
      'bedrooms': bedrooms,
      'bathrooms': bathrooms,
      'areaSqm': areaSqm,
      'propertyType': propertyType,
    };
  }
}

class ListingDiscoveryRepository {
  const ListingDiscoveryRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<OwnedListingDiscovery> read(String id) async =>
      OwnedListingDiscovery.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'properties',
            'mine',
            id,
            'discovery',
          ]),
        ),
      );

  Future<void> save(String id, OwnedListingDiscovery value) async {
    final response = await _account.sendAuthenticated('PUT', [
      'properties',
      'mine',
      id,
      'discovery',
    ], body: value.toJson());
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<OwnedListingSpecs> readSpecs(String id) async =>
      OwnedListingSpecs.fromJson(
        readApiObject(
          await _account.sendAuthenticated('GET', [
            'properties',
            'mine',
            id,
            'specs',
          ]),
        ),
      );

  Future<void> saveSpecs(String id, OwnedListingSpecs value) async {
    final response = await _account.sendAuthenticated('PUT', [
      'properties',
      'mine',
      id,
      'specs',
    ], body: value.toJson());
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final listingDiscoveryRepositoryProvider = Provider<ListingDiscoveryRepository>(
  (ref) =>
      ListingDiscoveryRepository(ref.watch(connectedAccountRepositoryProvider)),
);

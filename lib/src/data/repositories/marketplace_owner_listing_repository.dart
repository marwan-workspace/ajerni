import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_config.dart';
import 'connected_api.dart';

enum OwnerListingStatus { draft, available, reserved, rented, sold, archived }

/// An owner's own listing: public fields plus the private address and
/// lifecycle status the public `/properties` endpoint never returns.
class OwnedListing {
  const OwnedListing({
    required this.id,
    required this.title,
    required this.description,
    required this.city,
    required this.addressLine,
    required this.status,
    required this.priceJod,
    required this.bedrooms,
    required this.bathrooms,
    required this.areaSqm,
    required this.propertyType,
    this.coverPhotoId,
  });

  factory OwnedListing.fromJson(Map<String, dynamic> json) {
    final rent = json['monthlyRent'] as Map<String, dynamic>?;
    return OwnedListing(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      city: json['city'] as String,
      addressLine: json['addressLine'] as String,
      status: OwnerListingStatus.values.byName(json['status'] as String),
      priceJod: rent == null ? null : double.tryParse(rent['amount'] as String? ?? '')?.round(),
      bedrooms: json['bedrooms'] as int?,
      bathrooms: json['bathrooms'] as int?,
      areaSqm: json['areaSqm'] as int?,
      propertyType: json['propertyType'] as String?,
      coverPhotoId: json['coverPhotoId'] as String?,
    );
  }

  final String id;
  final String title;
  final String description;
  final String city;
  final String addressLine;
  final OwnerListingStatus status;
  final int? priceJod;
  final int? bedrooms;
  final int? bathrooms;
  final int? areaSqm;
  final String? propertyType;
  final String? coverPhotoId;

  bool get canArchive => status == OwnerListingStatus.draft || status == OwnerListingStatus.available;
  bool get canMarkRented => status == OwnerListingStatus.reserved;
  bool get canPublish => status == OwnerListingStatus.draft;
  bool get canUnpublish => status == OwnerListingStatus.available;
  bool get canUnarchive => status == OwnerListingStatus.archived;

  /// Public cover photo URL when this listing is published and has a cover photo.
  String? publicCoverPhotoUrl(ConnectedApi api) {
    final photoId = coverPhotoId;
    if (status != OwnerListingStatus.available || photoId == null || photoId.isEmpty) {
      return null;
    }
    return api.resolve(['properties', id, 'photos', photoId, 'content']).toString();
  }
}

class OwnedListingPage {
  const OwnedListingPage(this.items, this.nextCursor);
  final List<OwnedListing> items;
  final String? nextCursor;
}

/// A draft under construction. Ajerni only lists rentals, so unlike the
/// backend's `rent|sale|both` purpose this always saves as `rent`.
class OwnerDraft {
  const OwnerDraft({
    required this.title,
    required this.city,
    required this.addressLine,
    this.description = '',
    required this.priceJod,
  });

  final String title;
  final String city;
  final String addressLine;
  final String description;
  final int priceJod;

  Map<String, Object?> toJson() {
    final title = this.title.trim();
    final city = this.city.trim();
    final address = addressLine.trim();
    final description = this.description.trim();
    if (title.isEmpty || title.runes.length > 200) {
      throw const FormatException('Invalid title');
    }
    if (city.isEmpty || city.runes.length > 100) {
      throw const FormatException('Invalid city');
    }
    if (address.isEmpty || address.runes.length > 500) {
      throw const FormatException('Invalid address');
    }
    if (description.runes.length > 4000) {
      throw const FormatException('Description too long');
    }
    if (priceJod < 0) {
      throw const FormatException('Invalid price');
    }
    return {
      'title': title,
      'city': city,
      'addressLine': address,
      'description': description.isEmpty ? null : description,
      'listingPurpose': 'rent',
      'monthlyRentJod': priceJod.toString(),
      'salePriceJod': null,
    };
  }
}

/// Parses a non-negative integer, accepting both Western and Arabic-Indic
/// digits (`٠-٩` / `۰-۹`). Returns null when blank or non-numeric.
int? parseArabicInt(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final normalized = StringBuffer();
  for (final rune in trimmed.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      normalized.writeCharCode(0x30 + (rune - 0x0660));
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      normalized.writeCharCode(0x30 + (rune - 0x06F0));
    } else {
      normalized.writeCharCode(rune);
    }
  }
  return int.tryParse(normalized.toString());
}

/// Bedrooms/bathrooms/area/type. Every field is independently nullable on
/// the backend: sending null clears that spec rather than leaving it as-is.
class OwnedSpecs {
  const OwnedSpecs({this.bedrooms, this.bathrooms, this.areaSqm, this.propertyType});

  final int? bedrooms;
  final int? bathrooms;
  final int? areaSqm;
  final String? propertyType;

  factory OwnedSpecs.fromJson(Map<String, dynamic> json) => OwnedSpecs(
    bedrooms: json['bedrooms'] as int?,
    bathrooms: json['bathrooms'] as int?,
    areaSqm: json['areaSqm'] as int?,
    propertyType: json['propertyType'] as String?,
  );

  Map<String, Object?> toJson() {
    if (bedrooms != null && (bedrooms! < 0 || bedrooms! > 20)) {
      throw const FormatException('Invalid bedrooms');
    }
    if (bathrooms != null && (bathrooms! < 0 || bathrooms! > 20)) {
      throw const FormatException('Invalid bathrooms');
    }
    if (areaSqm != null && (areaSqm! < 10 || areaSqm! > 10000)) {
      throw const FormatException('Invalid area');
    }
    return {
      'bedrooms': bedrooms,
      'bathrooms': bathrooms,
      'areaSqm': areaSqm,
      'propertyType': propertyType,
    };
  }
}

/// A listing's public-search facets: free-text neighborhood, the amenity
/// chips shown on the public card, and the map pin. Edited separately from
/// [OwnedSpecs] because the backend stores them in their own table.
class OwnedDiscovery {
  const OwnedDiscovery({this.neighborhood, required this.amenities, this.latitudeE2, this.longitudeE2});

  factory OwnedDiscovery.fromJson(Map<String, dynamic> json) => OwnedDiscovery(
    neighborhood: json['neighborhood'] as String?,
    amenities: (json['amenities'] as List<dynamic>).cast<String>(),
    latitudeE2: json['latitudeE2'] as int?,
    longitudeE2: json['longitudeE2'] as int?,
  );

  final String? neighborhood;
  final List<String> amenities;
  final int? latitudeE2;
  final int? longitudeE2;

  OwnedDiscovery withAmenities(List<String> next) =>
      OwnedDiscovery(neighborhood: neighborhood, amenities: next, latitudeE2: latitudeE2, longitudeE2: longitudeE2);

  Map<String, Object?> toJson() => {
    'neighborhood': neighborhood,
    'amenities': amenities,
    'latitudeE2': latitudeE2,
    'longitudeE2': longitudeE2,
  };
}

class OwnerListingRepository {
  const OwnerListingRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<OwnedListingPage> list({String? cursor, OwnerListingStatus? status}) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['properties', 'mine'],
      query: {'limit': '20', 'cursor': ?cursor, if (status != null) 'status': status.name},
    );
    final data = readApiObject(response);
    return OwnedListingPage(
      (data['items'] as List<dynamic>).map((row) => OwnedListing.fromJson(row as Map<String, dynamic>)).toList(),
      data['nextCursor'] as String?,
    );
  }

  Future<OwnedListing> get(String id) async =>
      OwnedListing.fromJson(readApiObject(await _account.sendAuthenticated('GET', ['properties', 'mine', id])));

  Future<String> create(OwnerDraft draft) async {
    final response = await _account.sendAuthenticated('POST', ['properties'], body: draft.toJson());
    return readApiObject(response)['id'] as String;
  }

  Future<void> update(String id, OwnerDraft draft) async {
    readApiObject(await _account.sendAuthenticated('PUT', ['properties', 'drafts', id], body: draft.toJson()));
  }

  Future<void> publish(String id) => _transition(['properties', 'drafts', id, 'publish']);
  Future<void> archive(String id) => _transition(['properties', 'mine', id, 'archive']);
  Future<void> markRented(String id) => _transition(['properties', 'mine', id, 'mark-rented']);
  Future<void> unpublish(String id) => _transition(['properties', 'mine', id, 'unpublish']);
  Future<void> unarchive(String id) => _transition(['properties', 'mine', id, 'unarchive']);

  Future<void> _transition(List<String> path) async {
    final response = await _account.sendAuthenticated('POST', path);
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<OwnedSpecs> readSpecs(String id) async =>
      OwnedSpecs.fromJson(readApiObject(await _account.sendAuthenticated('GET', ['properties', 'mine', id, 'specs'])));

  Future<void> saveSpecs(String id, OwnedSpecs specs) async {
    final response = await _account.sendAuthenticated('PUT', ['properties', 'mine', id, 'specs'], body: specs.toJson());
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<OwnedDiscovery> readDiscovery(String id) async => OwnedDiscovery.fromJson(
    readApiObject(await _account.sendAuthenticated('GET', ['properties', 'mine', id, 'discovery'])),
  );

  Future<void> saveDiscovery(String id, OwnedDiscovery discovery) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['properties', 'mine', id, 'discovery'],
      body: discovery.toJson(),
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }
}

final ownerListingRepositoryProvider = Provider<OwnerListingRepository>(
  (ref) => OwnerListingRepository(ref.watch(connectedAccountRepositoryProvider)),
);

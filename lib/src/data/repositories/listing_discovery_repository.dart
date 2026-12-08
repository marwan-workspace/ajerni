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
}

final listingDiscoveryRepositoryProvider = Provider<ListingDiscoveryRepository>(
  (ref) =>
      ListingDiscoveryRepository(ref.watch(connectedAccountRepositoryProvider)),
);

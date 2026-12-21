import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'jod.dart';
import 'public_listings_repository.dart';

enum OwnerListingStatus { draft, available, reserved, rented, sold, archived }

class OwnedListing {
  const OwnedListing(this.listing, this.status, this.address);
  factory OwnedListing.fromJson(Map<String, dynamic> json) => OwnedListing(
    PublicListing.fromJson(json),
    OwnerListingStatus.values.byName(json['status'] as String),
    json['addressLine'] as String,
  );

  final PublicListing listing;
  final OwnerListingStatus status;
  final String address;

  bool get canArchive =>
      status == OwnerListingStatus.draft ||
      status == OwnerListingStatus.available;
}

class OwnedListingPage {
  const OwnedListingPage(this.items, this.nextCursor);
  final List<OwnedListing> items;
  final String? nextCursor;
}

class OwnerDraft {
  const OwnerDraft({
    required this.title,
    required this.city,
    required this.address,
    required this.purpose,
    this.description = '',
    this.rent = '',
    this.sale = '',
  });

  final String title;
  final String city;
  final String address;
  final String description;
  final PublicListingPurpose purpose;
  final String rent;
  final String sale;

  static String normalizePrice(String value) =>
      value.trim().replaceAllMapped(RegExp(r'[٠-٩۰-۹٫]'), (match) {
        final character = match[0]!;
        if (character == '٫') return '.';
        return ('٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'.indexOf(character) % 10).toString();
      });

  Map<String, Object?> toJson() {
    final title = this.title.trim();
    final city = this.city.trim();
    final address = this.address.trim();
    final description = this.description.trim();
    final rent = normalizePrice(this.rent);
    final sale = normalizePrice(this.sale);
    final needsRent = purpose != PublicListingPurpose.sale;
    final needsSale = purpose != PublicListingPurpose.rent;
    if (title.isEmpty ||
        title.runes.length > 200 ||
        city.isEmpty ||
        city.runes.length > 100 ||
        address.isEmpty ||
        address.runes.length > 500 ||
        description.runes.length > 4000 ||
        (needsRent && parseJodFils(rent) == null) ||
        (needsSale && parseJodFils(sale, allowSalePrice: true) == null)) {
      throw const FormatException('Invalid listing draft');
    }
    return {
      'title': title,
      'city': city,
      'addressLine': address,
      'description': description.isEmpty ? null : description,
      'listingPurpose': purpose.name,
      'monthlyRentJod': needsRent ? rent : null,
      'salePriceJod': needsSale ? sale : null,
    };
  }
}

class OwnerListingsRepository {
  const OwnerListingsRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<OwnedListingPage> list({
    String? cursor,
    OwnerListingStatus? status,
  }) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['properties', 'mine'],
      query: {
        'limit': '20',
        'cursor': ?cursor,
        if (status != null) 'status': status.name,
      },
    );
    final data = readApiObject(response);
    return OwnedListingPage(
      (data['items'] as List<dynamic>)
          .map((row) => OwnedListing.fromJson(row as Map<String, dynamic>))
          .toList(growable: false),
      data['nextCursor'] as String?,
    );
  }

  Future<OwnedListing> get(String id) async => OwnedListing.fromJson(
    readApiObject(
      await _account.sendAuthenticated('GET', ['properties', 'mine', id]),
    ),
  );

  Future<String> save(OwnerDraft draft, {String? id}) async {
    final response = await _account.sendAuthenticated(
      id == null ? 'POST' : 'PUT',
      [
        'properties',
        if (id != null) ...['drafts', id],
      ],
      body: draft.toJson(),
    );
    return readApiObject(response)['id'] as String;
  }

  Future<void> publish(String id) =>
      _transition(['properties', 'drafts', id, 'publish']);

  Future<void> archive(String id) =>
      _transition(['properties', 'mine', id, 'archive']);

  Future<void> unpublish(String id) =>
      _transition(['properties', 'mine', id, 'unpublish']);

  Future<void> unarchive(String id) =>
      _transition(['properties', 'mine', id, 'unarchive']);

  Future<void> markRented(String id) =>
      _transition(['properties', 'mine', id, 'mark-rented']);

  Future<void> _transition(List<String> path) async {
    final response = await _account.sendAuthenticated('POST', path);
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final ownerListingsRepositoryProvider = Provider<OwnerListingsRepository>(
  (ref) =>
      OwnerListingsRepository(ref.watch(connectedAccountRepositoryProvider)),
);

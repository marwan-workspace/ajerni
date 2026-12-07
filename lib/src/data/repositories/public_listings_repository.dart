import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_api.dart';

enum PublicListingPurpose { rent, sale, both }

class PublicListing {
  const PublicListing({
    required this.id,
    required this.title,
    required this.city,
    required this.purpose,
    this.description,
    this.monthlyRentJod,
    this.salePriceJod,
  });

  factory PublicListing.fromJson(Map<String, dynamic> json) => PublicListing(
    id: json['id'] as String,
    title: json['title'] as String,
    city: json['city'] as String,
    purpose: PublicListingPurpose.values.byName(
      json['listingPurpose'] as String,
    ),
    description: json['description'] as String?,
    monthlyRentJod: _jod(json['monthlyRent']),
    salePriceJod: _jod(json['salePrice']),
  );

  final String id;
  final String title;
  final String city;
  final PublicListingPurpose purpose;
  final String? description;
  final String? monthlyRentJod;
  final String? salePriceJod;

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
  });
  static final _price = RegExp(r'^(?:0|[1-9]\d{0,11})(?:\.\d{1,2}0?)?$');

  final DiscoveryPurpose purpose;
  final String city;
  final String min;
  final String max;

  bool get isValid {
    if (city.length > 100 ||
        (purpose == DiscoveryPurpose.all && (min.isNotEmpty || max.isNotEmpty)))
      return false;
    if ([min, max].any((p) => p.isNotEmpty && !_price.hasMatch(p)))
      return false;
    return min.isEmpty || max.isEmpty || double.parse(min) <= double.parse(max);
  }

  Map<String, String> get filterParameters => {
    if (city.isNotEmpty) 'city': city,
    if (purpose != DiscoveryPurpose.all) 'purpose': purpose.name,
    if (min.isNotEmpty) 'minPriceJod': min,
    if (max.isNotEmpty) 'maxPriceJod': max,
  };

  Map<String, String> parameters(String? cursor) => {
    'limit': '20',
    if (cursor != null) 'cursor': cursor,
    ...filterParameters,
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

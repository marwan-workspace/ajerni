import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'public_listings_repository.dart';

class SavedSearch {
  SavedSearch.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      name = data['name'] as String,
      alertsEnabled = data['alertsEnabled'] == true,
      filters = PublicListingQuery(
        purpose: DiscoveryPurpose.values.byName(
          data['purpose'] as String? ?? 'all',
        ),
        city: data['city'] as String? ?? '',
        min: data['minPriceJod'] as String? ?? '',
        max: data['maxPriceJod'] as String? ?? '',
      );

  final String id;
  final String name;
  final bool alertsEnabled;
  final PublicListingQuery filters;
}

typedef SavedSearchPage = ({List<SavedSearch> items, String? nextCursor});

class SavedSearchesRepository {
  const SavedSearchesRepository(this._account);

  final ConnectedAccountRepository _account;

  Future<SavedSearchPage> list(String? cursor) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['saved-searches'],
      query: {'limit': '20', 'cursor': ?cursor},
    );
    final data = readApiObject(response);
    return (
      items: [
        for (final row in data['items'] as List<dynamic>)
          SavedSearch.fromJson(row as Map<String, dynamic>),
      ],
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<void> save(String id, String name, PublicListingQuery filters) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['saved-searches', id],
      body: {'name': name, ...filters.filterParameters},
    );
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<void> remove(String id) async {
    final response = await _account.sendAuthenticated('DELETE', [
      'saved-searches',
      id,
    ]);
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }

  Future<void> setAlerts(String id, {required bool enabled}) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['saved-searches', id, 'alerts'],
      body: {'enabled': enabled},
    );
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final savedSearchesRepositoryProvider = Provider<SavedSearchesRepository>(
  (ref) =>
      SavedSearchesRepository(ref.watch(connectedAccountRepositoryProvider)),
);

import 'connected_account_config.dart';
import 'connected_api.dart';

enum SearchPurpose { all, rent, sale }

class SavedSearch {
  SavedSearch.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      name = data['name'] as String,
      alertsEnabled = data['alertsEnabled'] == true,
      purpose = SearchPurpose.values.byName(data['purpose'] as String? ?? 'all'),
      city = data['city'] as String? ?? '',
      minPriceJod = data['minPriceJod'] as String? ?? '',
      maxPriceJod = data['maxPriceJod'] as String? ?? '';

  final String id;
  final String name;
  final bool alertsEnabled;
  final SearchPurpose purpose;
  final String city;
  final String minPriceJod;
  final String maxPriceJod;
}

typedef SavedSearchPage = ({List<SavedSearch> items, String? nextCursor});

/// The signed-in person's saved searches (`/saved-searches`).
class SavedSearchesRepository {
  const SavedSearchesRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<SavedSearchPage> list([String? cursor]) async {
    final data = readApiObject(
      await _account.sendAuthenticated('GET', ['saved-searches'], query: {'limit': '20', 'cursor': ?cursor}),
    );
    return (
      items: [for (final row in data['items'] as List<dynamic>) SavedSearch.fromJson(row as Map<String, dynamic>)],
      nextCursor: data['nextCursor'] as String?,
    );
  }

  Future<void> save(
    String id,
    String name, {
    SearchPurpose purpose = SearchPurpose.all,
    String city = '',
    String minPriceJod = '',
    String maxPriceJod = '',
  }) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['saved-searches', id],
      body: {
        'name': name,
        if (city.isNotEmpty) 'city': city,
        if (purpose != SearchPurpose.all) 'purpose': purpose.name,
        if (minPriceJod.isNotEmpty) 'minPriceJod': minPriceJod,
        if (maxPriceJod.isNotEmpty) 'maxPriceJod': maxPriceJod,
      },
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<void> remove(String id) async {
    final response = await _account.sendAuthenticated('DELETE', ['saved-searches', id]);
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<void> setAlerts(String id, {required bool enabled}) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['saved-searches', id, 'alerts'],
      body: {'enabled': enabled},
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }
}

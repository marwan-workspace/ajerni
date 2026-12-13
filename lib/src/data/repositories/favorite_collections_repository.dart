import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'connected_account_repository.dart';
import 'connected_api.dart';
import 'public_listings_repository.dart';

class FavoriteCollection {
  FavoriteCollection.fromJson(Map<String, dynamic> row)
    : id = row['id'] as String,
      name = row['name'] as String,
      listingCount = row['listingCount'] as int,
      containsListing = row['containsListing'] as bool;

  final String id;
  final String name;
  final int listingCount;
  final bool containsListing;
}

class FavoriteCollectionsRepository {
  const FavoriteCollectionsRepository(this._account);
  final ConnectedAccountRepository _account;
  static const _root = ['favorites', 'collections'];

  Future<List<FavoriteCollection>> list({String? propertyId}) async {
    final data = readApiObject(
      await _account.sendAuthenticated(
        'GET',
        _root,
        query: {'propertyId': ?propertyId},
      ),
    );
    return (data['items'] as List<dynamic>)
        .map((row) => FavoriteCollection.fromJson(row as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<PublicListingPage> listings(String id, {String? cursor}) async =>
      PublicListingPage.fromJson(
        readApiObject(
          await _account.sendAuthenticated(
            'GET',
            [..._root, id, 'listings'],
            query: {'cursor': ?cursor},
          ),
        ),
      );

  Future<void> save(String id, String name) => _complete(
    _account.sendAuthenticated('PUT', [..._root, id], body: {'name': name}),
  );

  Future<void> delete(String id) =>
      _complete(_account.sendAuthenticated('DELETE', [..._root, id]));

  Future<void> setListing(String id, String listingId, bool saved) => _complete(
    _account.sendAuthenticated(saved ? 'PUT' : 'DELETE', [
      ..._root,
      id,
      'listings',
      listingId,
    ]),
  );

  Future<void> _complete(Future<http.Response> pending) async {
    final response = await pending;
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final favoriteCollectionsProvider = Provider<FavoriteCollectionsRepository>(
  (ref) => FavoriteCollectionsRepository(
    ref.watch(connectedAccountRepositoryProvider),
  ),
);

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'connected_account_repository.dart';
import 'connected_api.dart';

class ListingPhoto {
  ListingPhoto.fromJson(Map<String, dynamic> row)
    : id = row['id'] as String,
      caption = row['caption'] as String;

  final String id;
  final String caption;
}

class ListingGalleryRepository {
  const ListingGalleryRepository(this._api, this._getAccount);
  final ConnectedApi _api;
  final ConnectedAccountRepository Function() _getAccount;
  ConnectedAccountRepository get _account => _getAccount();

  List<String> _path(String propertyId, bool owner) => [
    'properties',
    if (owner) 'mine',
    propertyId,
    'photos',
  ];

  Future<List<ListingPhoto>> list(
    String propertyId, {
    bool owner = false,
  }) async {
    final path = _path(propertyId, owner);
    final value = readApiObject(
      await (owner
          ? _account.sendAuthenticated('GET', path)
          : _api.send('GET', path)),
    );
    return (value['items'] as List<dynamic>)
        .map((row) => ListingPhoto.fromJson(row as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Uint8List> read(
    String propertyId,
    String photoId, {
    bool owner = false,
  }) async {
    final path = [..._path(propertyId, owner), photoId, 'content'];
    final response = await (owner
        ? _account.sendAuthenticated('GET', path)
        : _api.send('GET', path));
    if (response.statusCode != 200) {
      throw ConnectedApiException(response.statusCode);
    }
    if (response.headers['content-type']?.split(';').first != 'image/webp' ||
        response.bodyBytes.length > 512 * 1024) {
      throw const FormatException('Unexpected listing image response');
    }
    return response.bodyBytes;
  }

  Future<ListingPhoto> add(
    String propertyId,
    Uint8List bytes,
    String contentType,
    String key,
  ) async {
    final receipt = readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['properties', 'mine', propertyId, 'photo-uploads'],
        commandKey: key,
        body: {'contentType': contentType},
      ),
    );
    final id = receipt['id'] as String;
    if (receipt['status'] == 'reserved') {
      try {
        await _account.uploadListingPhoto(propertyId, id, bytes, contentType);
      } on ConnectedApiException catch (failure) {
        if (failure.status == 401) rethrow;
        final latest = readApiObject(
          await _account.sendAuthenticated('GET', [
            'properties',
            'mine',
            propertyId,
            'photo-uploads',
            id,
          ]),
        );
        if (!{'quarantined', 'closed'}.contains(latest['status'])) rethrow;
      }
    }
    final finalized = await _account.sendAuthenticated('PUT', [
      ..._path(propertyId, true),
      id,
      'finalize',
    ]);
    return ListingPhoto.fromJson(readApiObject(finalized));
  }

  Future<void> caption(String propertyId, String photoId, String caption) =>
      _complete(
        _account.sendAuthenticated(
          'PUT',
          [..._path(propertyId, true), photoId, 'caption'],
          body: {'caption': caption},
        ),
      );

  Future<void> order(String propertyId, List<String> ids) => _complete(
    _account.sendAuthenticated(
      'PUT',
      [..._path(propertyId, true), 'order'],
      body: {'ids': ids},
    ),
  );

  Future<void> remove(String propertyId, String photoId) => _complete(
    _account.sendAuthenticated('DELETE', [..._path(propertyId, true), photoId]),
  );

  Future<void> _complete(Future<http.Response> pending) async {
    final response = await pending;
    if (response.statusCode != 204) {
      throw ConnectedApiException(response.statusCode);
    }
  }
}

final listingGalleryRepositoryProvider = Provider<ListingGalleryRepository>(
  (ref) => ListingGalleryRepository(
    ref.watch(connectedApiProvider),
    () => ref.read(connectedAccountRepositoryProvider),
  ),
);

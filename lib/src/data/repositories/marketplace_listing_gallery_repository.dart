import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_config.dart';
import 'connected_api.dart';

/// One photo in a listing's gallery. The lowest [position] is the cover.
class ListingPhoto {
  const ListingPhoto({required this.id, required this.position, required this.caption});

  factory ListingPhoto.fromJson(Map<String, dynamic> json) => ListingPhoto(
    id: json['id'] as String,
    position: json['position'] as int,
    caption: json['caption'] as String? ?? '',
  );

  final String id;
  final int position;
  final String caption;
}

class ListingGallery {
  const ListingGallery(this.items);
  final List<ListingPhoto> items;
}

/// A reserved upload slot: the client PUTs raw bytes to Storage at
/// [objectPath] in [bucket], then polls until [status] is `quarantined`.
class ListingPhotoReceipt {
  const ListingPhotoReceipt({
    required this.id,
    required this.bucket,
    required this.objectPath,
    required this.contentType,
    required this.status,
  });

  factory ListingPhotoReceipt.fromJson(Map<String, dynamic> json) => ListingPhotoReceipt(
    id: json['id'] as String,
    bucket: json['bucket'] as String,
    objectPath: json['objectPath'] as String,
    contentType: json['contentType'] as String,
    status: json['status'] as String,
  );

  final String id;
  final String bucket;
  final String objectPath;
  final String contentType;
  final String status;
}

/// Listing photo gallery: quarantine upload, finalize into WebP, caption,
/// reorder and delete (handoff section 13).
class ListingGalleryRepository {
  const ListingGalleryRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<ListingGallery> listOwned(String propertyId) async {
    final response = await _account.sendAuthenticated('GET', ['properties', 'mine', propertyId, 'photos']);
    final data = readApiObject(response);
    return ListingGallery(
      (data['items'] as List<dynamic>).map((row) => ListingPhoto.fromJson(row as Map<String, dynamic>)).toList(),
    );
  }

  Future<Uint8List> readOwned(String propertyId, String photoId) async {
    final response = await _account.sendAuthenticated(
      'GET',
      ['properties', 'mine', propertyId, 'photos', photoId, 'content'],
    );
    if (response.statusCode != 200) throw ConnectedApiException(response.statusCode);
    return response.bodyBytes;
  }

  Future<ListingPhotoReceipt> _reserve(String propertyId, String contentType) async {
    final response = await _account.sendAuthenticated(
      'POST',
      ['properties', 'mine', propertyId, 'photo-uploads'],
      body: {'contentType': contentType},
      commandKey: newConnectedCommandKey(),
    );
    return ListingPhotoReceipt.fromJson(readApiObject(response));
  }

  Future<ListingPhotoReceipt> _pollReceipt(String propertyId, String uploadId) async {
    for (var attempt = 0; attempt < 6; attempt++) {
      final response = await _account.sendAuthenticated(
        'GET',
        ['properties', 'mine', propertyId, 'photo-uploads', uploadId],
      );
      final receipt = ListingPhotoReceipt.fromJson(readApiObject(response));
      if (receipt.status == 'quarantined') return receipt;
      if (receipt.status != 'reserved') throw const ConnectedApiException(409);
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    throw const ConnectedApiException(408);
  }

  Future<ListingPhoto> _finalize(String propertyId, String uploadId) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['properties', 'mine', propertyId, 'photos', uploadId, 'finalize'],
    );
    return ListingPhoto.fromJson(readApiObject(response));
  }

  /// Reserves a slot, uploads [bytes] to the quarantine bucket, then
  /// finalizes it into the gallery (the server re-encodes to WebP).
  Future<ListingPhoto> add(String propertyId, List<int> bytes, String contentType) async {
    final receipt = await _reserve(propertyId, contentType);
    await _account.uploadStorageObject(
      bucket: receipt.bucket,
      objectPath: receipt.objectPath,
      bytes: bytes,
      contentType: contentType,
    );
    await _pollReceipt(propertyId, receipt.id);
    return _finalize(propertyId, receipt.id);
  }

  Future<void> setCaption(String propertyId, String photoId, String caption) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['properties', 'mine', propertyId, 'photos', photoId, 'caption'],
      body: {'caption': caption},
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<void> order(String propertyId, List<String> ids) async {
    final response = await _account.sendAuthenticated(
      'PUT',
      ['properties', 'mine', propertyId, 'photos', 'order'],
      body: {'ids': ids},
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }

  Future<void> remove(String propertyId, String photoId) async {
    final response = await _account.sendAuthenticated(
      'DELETE',
      ['properties', 'mine', propertyId, 'photos', photoId],
    );
    if (response.statusCode != 204) throw ConnectedApiException(response.statusCode);
  }
}

final listingGalleryRepositoryProvider = Provider<ListingGalleryRepository>(
  (ref) => ListingGalleryRepository(ref.watch(connectedAccountRepositoryProvider)),
);

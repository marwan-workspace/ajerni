import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_account_repository.dart';
import 'connected_api.dart';

const maintenancePhotoSourceLimit = 512 * 1024;

typedef MaintenancePhoto = ({String id, int position});
typedef MaintenancePhotos = ({bool canUpload, List<MaintenancePhoto> items});

class MaintenancePhotosRepository {
  const MaintenancePhotosRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<MaintenancePhotos> list(String requestId) async {
    final result = readApiObject(
      await _account.sendAuthenticated('GET', [
        'maintenance',
        requestId,
        'photos',
      ]),
    );
    return (
      canUpload: result['canUpload'] as bool,
      items: (result['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (row) =>
                (id: row['id'] as String, position: row['position'] as int),
          )
          .toList(growable: false),
    );
  }

  Future<void> add(
    String requestId,
    Uint8List bytes,
    String type,
    String key,
  ) async {
    final result = readApiObject(
      await _account.sendAuthenticated(
        'POST',
        ['maintenance', requestId, 'photos'],
        body: {'contentType': type, 'image': base64Encode(bytes)},
        commandKey: key,
      ),
    );
    if (result['id'] is! String) {
      throw const FormatException('Unexpected maintenance photo receipt');
    }
  }

  Future<Uint8List> read(String requestId, String photoId) async {
    final result = await _account.sendAuthenticated('GET', [
      'maintenance',
      requestId,
      'photos',
      photoId,
      'content',
    ]);
    if (result.statusCode != 200) {
      throw ConnectedApiException(result.statusCode);
    }
    if (result.headers['content-type']?.split(';').first != 'image/webp' ||
        result.bodyBytes.isEmpty ||
        result.bodyBytes.length > 512 * 1024) {
      throw const FormatException('Unexpected maintenance photo');
    }
    return result.bodyBytes;
  }
}

final maintenancePhotosRepositoryProvider =
    Provider<MaintenancePhotosRepository>(
      (ref) => MaintenancePhotosRepository(
        ref.watch(connectedAccountRepositoryProvider),
      ),
    );

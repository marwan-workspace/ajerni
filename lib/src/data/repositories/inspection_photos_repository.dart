import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connected_accounts.dart';
import 'connected_api.dart';

class InspectionPhoto {
  InspectionPhoto.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      position = json['position'] as int;
  final String id;
  final int position;
}

class InspectionPhotos {
  InspectionPhotos.fromJson(Map<String, dynamic> json)
    : canUpload = json['canUpload'] as bool,
      items = _photos(json['items']),
      pending = _photos(json['pending']);
  final bool canUpload;
  final List<InspectionPhoto> items;
  final List<InspectionPhoto> pending;

  static List<InspectionPhoto> _photos(Object? value) => (value as List)
      .cast<Map<String, dynamic>>()
      .map(InspectionPhoto.fromJson)
      .toList();
}

class InspectionPhotosRepository {
  const InspectionPhotosRepository(this._account);
  final ConnectedAccountRepository _account;

  Future<InspectionPhotos> list(String id) async => InspectionPhotos.fromJson(
    readApiObject(
      await _account.sendAuthenticated('GET', ['inspections', id, 'photos']),
    ),
  );

  Future<Uint8List> read(String id, String photoId) async {
    final response = await _account.sendAuthenticated('GET', [
      'inspections',
      id,
      'photos',
      photoId,
      'content',
    ]);
    if (response.statusCode != 200) {
      throw ConnectedApiException(response.statusCode);
    }
    if (response.headers['content-type']?.split(';').first != 'image/webp' ||
        response.bodyBytes.isEmpty ||
        response.bodyBytes.length > 512 * 1024) {
      throw const FormatException('Unexpected inspection photo');
    }
    return response.bodyBytes;
  }

  Future<void> finish(String id, String photoId) async {
    final result = readApiObject(
      await _account.sendAuthenticated('PUT', [
        'inspections',
        id,
        'photos',
        photoId,
        'finalize',
      ]),
    );
    if (result['status'] != 'processed') {
      throw const FormatException('Unexpected inspection photo state');
    }
  }

  Future<void> add(
    String id,
    Uint8List bytes,
    String contentType,
    String commandKey,
  ) async {
    final path = ['inspections', id, 'evidence-uploads'];
    final receipt = readApiObject(
      await _account.sendAuthenticated(
        'POST',
        path,
        body: {'contentType': contentType},
        commandKey: commandKey,
      ),
    );
    final photoId = receipt['id'] as String;
    if (receipt['status'] == 'processed') return;
    if (receipt['status'] == 'reserved') {
      try {
        await _account.uploadStorageObject(
          bucket: 'inspection-evidence-quarantine',
          objectPath:
              '$id/$photoId.${contentType == 'image/png' ? 'png' : 'jpg'}',
          bytes: bytes,
          contentType: contentType,
        );
      } on ConnectedApiException catch (error) {
        if (error.status == 401) rethrow;
        final latest = readApiObject(
          await _account.sendAuthenticated('GET', [...path, photoId]),
        );
        if (!{'quarantined', 'processed'}.contains(latest['status'])) rethrow;
      }
    }
    await finish(id, photoId);
  }
}

final inspectionPhotosRepositoryProvider = Provider<InspectionPhotosRepository>(
  (ref) =>
      InspectionPhotosRepository(ref.watch(connectedAccountRepositoryProvider)),
);

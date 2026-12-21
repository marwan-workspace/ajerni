import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/maintenance_photos_repository.dart';
import '../auth/connected_account_screen.dart';

class ConnectedMaintenancePhotos extends ConsumerStatefulWidget {
  const ConnectedMaintenancePhotos({
    super.key,
    required this.requestId,
    required this.actor,
  });

  final String requestId;
  final String actor;

  @override
  ConsumerState<ConnectedMaintenancePhotos> createState() => _PhotosState();
}

class _PhotosState extends ConsumerState<ConnectedMaintenancePhotos> {
  AsyncValue<MaintenancePhotos> _photos = const AsyncLoading();
  int _loadGeneration = 0;
  ({Uint8List bytes, String type, String key})? _pending;
  bool _busy = false;
  String? _error;

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;
  MaintenancePhotosRepository get _repository =>
      ref.read(maintenancePhotosRepositoryProvider);
  Future<T> _request<T>(Future<T> Function() request) =>
      ref.read(connectedAccountProvider.notifier).runAuthenticated(request);

  Future<void> _reload() async {
    if (!_sameActor) return;
    final generation = ++_loadGeneration;
    setState(() {
      _photos = const AsyncLoading();
    });
    final result = await AsyncValue.guard(
      () => _request(() => _repository.list(widget.requestId)),
    );
    if (!mounted || !_sameActor || generation != _loadGeneration) return;
    setState(() {
      _photos = result;
    });
  }

  String? _format(Uint8List bytes) {
    const jpeg = [255, 216, 255];
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    bool startsWith(List<int> header) =>
        bytes.length >= header.length &&
        Iterable<int>.generate(
          header.length,
        ).every((i) => bytes[i] == header[i]);
    if (startsWith(jpeg)) return 'image/jpeg';
    if (startsWith(png)) return 'image/png';
    return null;
  }

  Future<void> _change({required bool pick}) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (pick) {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1280,
          maxHeight: 1280,
          imageQuality: 72,
          requestFullMetadata: false,
        );
        if (file == null || !mounted || !_sameActor) return;
        _pending = null;
        if (await file.length() > maintenancePhotoSourceLimit) {
          throw const ConnectedApiException(400);
        }
        if (!mounted || !_sameActor) return;
        final bytes = await file.readAsBytes();
        if (!mounted || !_sameActor) return;
        final type = _format(bytes);
        if (type == null || bytes.length > maintenancePhotoSourceLimit) {
          throw const ConnectedApiException(400);
        }
        _pending = (bytes: bytes, type: type, key: newConnectedCommandKey());
      }
      final upload = _pending;
      if (upload == null) return;
      await _request(
        () => _repository.add(
          widget.requestId,
          upload.bytes,
          upload.type,
          upload.key,
        ),
      );
      _pending = null;
      if (mounted) _reload();
    } on Exception catch (error) {
      if (!mounted || !_sameActor) return;
      final status = error is ConnectedApiException ? error.status : null;
      if (status == 400 || status == 409 || status == 404) _pending = null;
      setState(
        () => _error = switch (status) {
          400 => 'maintenancePhotoUnsupported',
          409 => 'maintenancePhotoUnavailable',
          _ => 'connectedAccountError',
        },
      );
      if (status == 409 || status == 404) _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _view(MaintenancePhoto photo) {
    if (!_sameActor) return;
    final loading = _request(
      () => _repository.read(widget.requestId, photo.id),
    );
    showDialog<void>(
      context: context,
      builder: (_) => Consumer(
        builder: (context, ref, _) => AlertDialog(
          title: Text(
            context.t('maintenancePhotoNumber', {
              'number': photo.position.toString(),
            }),
          ),
          content:
              ref.watch(connectedAccountProvider)?.profile?.id != widget.actor
              ? Text(context.t('connectedSignIn'))
              : FutureBuilder<Uint8List>(
                  future: loading,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Text(context.t('connectedAccountError'));
                    }
                    return InteractiveViewer(
                      child: Image.memory(
                        snapshot.requireData,
                        fit: BoxFit.contain,
                      ),
                    );
                  },
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.t('cancel')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    return ExpansionTile(
      title: Text(context.t('maintenancePhotosTitle')),
      tilePadding: EdgeInsets.zero,
      onExpansionChanged: (open) {
        if (open) _reload();
      },
      children: [
        _photos.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, stack) =>
              TextButton(onPressed: _reload, child: Text(context.t('retry'))),
          data: (photos) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (photos.items.isEmpty)
                  Text(context.t('maintenancePhotosEmpty')),
                for (final photo in photos.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.image_outlined),
                    title: Text(
                      context.t('maintenancePhotoNumber', {
                        'number': photo.position.toString(),
                      }),
                    ),
                    onTap: () => _view(photo),
                  ),
                if (_busy) const LinearProgressIndicator(),
                if (_error case final String key) Text(context.t(key)),
                if (photos.canUpload)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _change(pick: _pending == null),
                    child: Text(
                      context.t(
                        _pending == null ? 'maintenancePhotoAdd' : 'retry',
                      ),
                    ),
                  ),
                if (_pending != null)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _pending = null;
                            _error = null;
                          }),
                    child: Text(context.t('cancel')),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

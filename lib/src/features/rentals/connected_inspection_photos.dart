import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/inspection_photos_repository.dart';
import '../auth/connected_account_screen.dart';

class ConnectedInspectionPhotos extends ConsumerStatefulWidget {
  const ConnectedInspectionPhotos({
    super.key,
    required this.inspectionId,
    required this.actor,
  });
  final String inspectionId;
  final String actor;

  @override
  ConsumerState<ConnectedInspectionPhotos> createState() =>
      _ConnectedInspectionPhotosState();
}

class _ConnectedInspectionPhotosState
    extends ConsumerState<ConnectedInspectionPhotos> {
  Future<InspectionPhotos>? _listing;
  ({Uint8List bytes, String type, String key})? _selection;
  bool _busy = false;
  String? _error;

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;
  InspectionPhotosRepository get _repo =>
      ref.read(inspectionPhotosRepositoryProvider);
  Future<T> _request<T>(Future<T> Function() action) =>
      ref.read(connectedAccountProvider.notifier).runAuthenticated(action);

  void _reload() {
    if (!_sameActor) return;
    final request = _request(() => _repo.list(widget.inspectionId));
    setState(() {
      _listing = request;
    });
  }

  Future<void> _pick() async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (file == null || !mounted || !_sameActor) return;
      final size = await file.length();
      if (!mounted || !_sameActor) return;
      if (size > 5 * 1024 * 1024) {
        setState(() {
          _error = 'inspectionPhotoUnsupported';
        });
        return;
      }
      final bytes = await file.readAsBytes();
      final type = _format(bytes);
      if (!mounted || !_sameActor) return;
      if (type == null || bytes.length > 5 * 1024 * 1024) {
        setState(() {
          _error = 'inspectionPhotoUnsupported';
        });
        return;
      }
      _selection = (bytes: bytes, type: type, key: newConnectedCommandKey());
    } on Exception {
      if (mounted) {
        setState(() {
          _error = 'connectedAccountError';
        });
      }
      return;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
    if (mounted && _selection != null) await _upload();
  }

  String? _format(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= png.length &&
        List.generate(
          png.length,
          (index) => bytes[index] == png[index],
        ).every((same) => same)) {
      return 'image/png';
    }
    return null;
  }

  Future<void> _upload() async {
    final selection = _selection;
    if (selection == null) return;
    await _change(
      () => _repo.add(
        widget.inspectionId,
        selection.bytes,
        selection.type,
        selection.key,
      ),
    );
  }

  Future<void> _change(Future<void> Function() action) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _request(action);
      _selection = null;
    } on Exception catch (error) {
      final unsupported = error is ConnectedApiException && error.status == 400;
      if (unsupported) _selection = null;
      if (mounted && _sameActor) {
        setState(() {
          _error = unsupported
              ? 'inspectionPhotoUnsupported'
              : 'connectedAccountError';
        });
      }
    } finally {
      if (mounted && _sameActor) {
        setState(() {
          _busy = false;
        });
        _reload();
      }
    }
  }

  void _view(InspectionPhoto photo) {
    if (!_sameActor) return;
    final request = _request(() => _repo.read(widget.inspectionId, photo.id));
    showDialog<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final currentActor = ref.watch(connectedAccountProvider)?.profile?.id;
          return AlertDialog(
            title: Text(
              context.t('inspectionPhotoNumber', {'number': photo.position}),
            ),
            content: currentActor != widget.actor
                ? Text(context.t('connectedSignIn'))
                : FutureBuilder<Uint8List>(
                    future: request,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Text(context.t('connectedAccountError'));
                      }
                      if (!snapshot.hasData) {
                        return const SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return Image.memory(
                        snapshot.requireData,
                        fit: BoxFit.contain,
                      );
                    },
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.t('cancel')),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(context.t('inspectionPhotosTitle')),
      onExpansionChanged: (open) {
        if (open) _reload();
      },
      children: [
        FutureBuilder<InspectionPhotos>(
          future: _listing,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return TextButton(
                onPressed: _reload,
                child: Text(context.t('retry')),
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final data = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data.items.isEmpty)
                  Text(context.t('inspectionPhotosEmpty')),
                for (final photo in data.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.photo_outlined),
                    title: Text(
                      context.t('inspectionPhotoNumber', {
                        'number': photo.position,
                      }),
                    ),
                    onTap: () => _view(photo),
                  ),
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  Text(context.t('inspectionPhotoWorking')),
                ],
                if (_error case final String key) Text(context.t(key)),
                for (final photo in data.pending)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _change(
                            () => _repo.finish(widget.inspectionId, photo.id),
                          ),
                    child: Text(
                      context.t('inspectionPhotoFinish', {
                        'number': photo.position,
                      }),
                    ),
                  ),
                if (data.canUpload && _selection != null)
                  OutlinedButton(
                    onPressed: _busy ? null : _upload,
                    child: Text(context.t('retry')),
                  ),
                if (data.canUpload)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(context.t('inspectionPhotoAdd')),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_gallery_repository.dart';
import '../auth/connected_account_screen.dart';

final _publicPhotos = FutureProvider.autoDispose
    .family<List<ListingPhoto>, String>(
      (ref, listingId) =>
          ref.watch(listingGalleryRepositoryProvider).list(listingId),
    );

final _photoBytes = FutureProvider.autoDispose
    .family<Uint8List, ({String listingId, String photoId, String? actorId})>((
      ref,
      key,
    ) {
      final repository = ref.watch(listingGalleryRepositoryProvider);
      if (key.actorId == null) {
        return repository.read(key.listingId, key.photoId);
      }
      if (ref.watch(connectedAccountProvider)?.profile?.id != key.actorId) {
        throw const ConnectedApiException(401);
      }
      return ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.read(key.listingId, key.photoId, owner: true),
          );
    });

class ListingCover extends ConsumerWidget {
  const ListingCover({
    super.key,
    required this.listingId,
    required this.photoId,
    this.actorId,
  });
  final String listingId;
  final String photoId;
  final String? actorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = _photoBytes((
      listingId: listingId,
      photoId: photoId,
      actorId: actorId,
    ));
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: ref
          .watch(image)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: IconButton(
                tooltip: context.t('listingPhotosRetry'),
                onPressed: () => ref.invalidate(image),
                icon: const Icon(Icons.refresh),
              ),
            ),
            data: (bytes) => Image.memory(
              bytes,
              fit: BoxFit.cover,
              cacheWidth: actorId == null ? 960 : 256,
              semanticLabel: context.t('listingPhotosTitle'),
              errorBuilder: (_, _, _) =>
                  const Center(child: Icon(Icons.apartment_outlined, size: 44)),
            ),
          ),
    );
  }
}

class _PhotoImage extends ConsumerWidget {
  const _PhotoImage({
    required this.listingId,
    required this.photo,
    this.actorId,
    this.fit = BoxFit.cover,
  });
  final BoxFit fit;
  final String listingId;
  final ListingPhoto photo;
  final String? actorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = _photoBytes((
      listingId: listingId,
      photoId: photo.id,
      actorId: actorId,
    ));
    return ref
        .watch(provider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: IconButton(
              tooltip: context.t('retry'),
              onPressed: () => ref.invalidate(provider),
              icon: const Icon(Icons.broken_image_outlined),
            ),
          ),
          data: (bytes) => Image.memory(
            bytes,
            width: double.infinity,
            height: double.infinity,
            fit: fit,
            semanticLabel: photo.caption.isEmpty
                ? context.t('listingPhotosTitle')
                : photo.caption,
            errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.broken_image_outlined)),
          ),
        );
  }
}

class PublicListingGallery extends ConsumerWidget {
  const PublicListingGallery({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(_publicPhotos(listingId))
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => TextButton.icon(
          onPressed: () => ref.invalidate(_publicPhotos(listingId)),
          icon: const Icon(Icons.refresh),
          label: Text(context.t('listingPhotosRetry')),
        ),
        data: (photos) => photos.isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  height: 260,
                  child: PageView.builder(
                    itemCount: photos.length,
                    itemBuilder: (context, index) {
                      final photo = photos[index];
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fill(
                            child: Semantics(
                              button: true,
                              label: context.t('marketplacePhoto'),
                              child: GestureDetector(
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (context) => Scaffold(
                                      appBar: AppBar(
                                        title: Text(
                                          context.t('listingPhotosCounter', {
                                            'current': index + 1,
                                            'total': photos.length,
                                          }),
                                        ),
                                      ),
                                      body: InteractiveViewer(
                                        maxScale: 5,
                                        child: _PhotoImage(
                                          listingId: listingId,
                                          photo: photo,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                child: _PhotoImage(
                                  listingId: listingId,
                                  photo: photo,
                                ),
                              ),
                            ),
                          ),
                          PositionedDirectional(
                            bottom: 12,
                            start: 16,
                            end: 16,
                            child: IgnorePointer(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (photo.caption.isNotEmpty)
                                    Expanded(
                                      child: Text(
                                        photo.caption,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          backgroundColor: Colors.black87,
                                        ),
                                      ),
                                    ),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      child: Text(
                                        context.t('listingPhotosCounter', {
                                          'current': index + 1,
                                          'total': photos.length,
                                        }),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
      );
}

class OwnerListingGallery extends ConsumerWidget {
  const OwnerListingGallery({
    super.key,
    required this.actorId,
    required this.listingId,
    required this.canUpload,
    this.inline = false,
  });
  final String actorId;
  final String listingId;
  final bool canUpload;
  final bool inline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final body = ref.watch(connectedAccountProvider)?.profile?.id == actorId
        ? _OwnerPhotos(
            key: ValueKey((actorId, listingId)),
            actorId: actorId,
            listingId: listingId,
            canUpload: canUpload,
          )
        : Center(child: Text(context.t('connectedSignIn')));
    return inline
        ? body
        : Scaffold(
            appBar: AppBar(title: Text(context.t('listingPhotosTitle'))),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: body,
            ),
          );
  }
}

class _OwnerPhotos extends ConsumerStatefulWidget {
  const _OwnerPhotos({
    super.key,
    required this.actorId,
    required this.listingId,
    required this.canUpload,
  });
  final String actorId;
  final String listingId;
  final bool canUpload;

  @override
  ConsumerState<_OwnerPhotos> createState() => _OwnerPhotosState();
}

enum _PhotoAction { caption, cover, up, down, remove }

class _OwnerPhotosState extends ConsumerState<_OwnerPhotos> {
  static const _maxSourceBytes = 5 * 1024 * 1024;
  late Future<List<ListingPhoto>> _photos;
  ({Uint8List bytes, String contentType, String key})? _pending;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _photos = _read();
  }

  ListingGalleryRepository get _repository =>
      ref.read(listingGalleryRepositoryProvider);

  Future<List<ListingPhoto>> _read() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(() => _repository.list(widget.listingId, owner: true));

  void _refresh() => setState(() {
    _photos = _read();
  });

  Future<void> _add() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_pending == null) {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
          maxWidth: 2400,
          maxHeight: 2400,
          imageQuality: 92,
        );
        if (file == null || !mounted) return;
        if (await file.length() > _maxSourceBytes) {
          throw const FormatException();
        }
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        final type = _imageType(bytes);
        if (bytes.length > _maxSourceBytes || type == null) {
          throw const FormatException();
        }
        _pending = (
          bytes: bytes,
          contentType: type,
          key: newConnectedCommandKey(),
        );
      }
      if (ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
        return;
      }
      final chosen = _pending!;
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => _repository.add(
              widget.listingId,
              chosen.bytes,
              chosen.contentType,
              chosen.key,
            ),
          );
      _pending = null;
      if (mounted) _refresh();
    } on FormatException {
      if (mounted) setState(() => _error = 'listingPhotosInvalid');
    } on ConnectedApiException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.status == 400 || error.status == 413) {
          _pending = null;
          _error = 'listingPhotosInvalid';
        } else if (error.status == 404 || error.status == 409) {
          _pending = null;
          _error = 'listingPhotosChanged';
        } else {
          _error = 'connectedAccountError';
        }
      });
    } on Exception {
      if (mounted) setState(() => _error = 'connectedAccountError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _imageType(Uint8List bytes) {
    if (bytes.length < 8) return null;
    if (bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) {
      return 'image/jpeg';
    }
    final header = ByteData.sublistView(bytes);
    return header.getUint32(0) == 0x89504e47 &&
            header.getUint32(4) == 0x0d0a1a0a
        ? 'image/png'
        : null;
  }

  Future<void> _change(Future<void> Function() action) async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(action);
    } on Exception {
      if (mounted) setState(() => _error = 'connectedAccountError');
    } finally {
      if (mounted) {
        _refresh();
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _perform(
    _PhotoAction action,
    List<ListingPhoto> photos,
    int index,
  ) async {
    final photo = photos[index];
    switch (action) {
      case _PhotoAction.caption:
        var caption = photo.caption;
        final value = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.t('listingPhotosCaption')),
            content: TextFormField(
              initialValue: caption,
              maxLength: 140,
              maxLines: 2,
              onChanged: (value) => caption = value,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, caption.trim()),
                child: Text(context.t('save')),
              ),
            ],
          ),
        );
        if (mounted && value != null) {
          await _change(
            () => _repository.caption(widget.listingId, photo.id, value),
          );
        }
      case _PhotoAction.remove:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(context.t('listingPhotosConfirmRemove')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(context.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.t('listingPhotosRemove')),
              ),
            ],
          ),
        );
        if (mounted && confirmed == true) {
          await _change(() => _repository.remove(widget.listingId, photo.id));
        }
      case _PhotoAction.cover || _PhotoAction.up || _PhotoAction.down:
        final ids = photos.map((photo) => photo.id).toList();
        final target = switch (action) {
          _PhotoAction.cover => 0,
          _PhotoAction.up => index - 1,
          _ => index + 1,
        };
        ids.insert(target, ids.removeAt(index));
        await _change(() => _repository.order(widget.listingId, ids));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ListingPhoto>>(
    future: _photos,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t('connectedAccountError'),
          onRetry: _refresh,
        );
      }
      final photos = snapshot.requireData;
      final colors = Theme.of(context).colorScheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(context.t(_error!)),
          if (_pending != null && !_busy)
            TextButton(
              onPressed: () => setState(() {
                _pending = null;
                _error = null;
              }),
              child: Text(context.t('cancel')),
            ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var index = 0; index < photos.length; index++)
                SizedBox(
                  width: 96,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          AppDimens.inputRadiusLarge,
                        ),
                        child: SizedBox.square(
                          dimension: 96,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _PhotoImage(
                                listingId: widget.listingId,
                                photo: photos[index],
                                actorId: widget.actorId,
                              ),
                              PositionedDirectional(
                                end: 0,
                                top: 0,
                                child: Material(
                                  shape: const CircleBorder(),
                                  color: Colors.black54,
                                  child: PopupMenuButton<_PhotoAction>(
                                    iconColor: Colors.white,
                                    enabled: !_busy,
                                    onSelected: (action) =>
                                        _perform(action, photos, index),
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        value: _PhotoAction.caption,
                                        child: Text(
                                          context.t('listingPhotosCaption'),
                                        ),
                                      ),
                                      if (index > 0) ...[
                                        PopupMenuItem(
                                          value: _PhotoAction.cover,
                                          child: Text(
                                            context.t('listingPhotosSetCover'),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: _PhotoAction.up,
                                          child: Text(
                                            context.t('listingPhotosUp'),
                                          ),
                                        ),
                                      ],
                                      if (index + 1 < photos.length)
                                        PopupMenuItem(
                                          value: _PhotoAction.down,
                                          child: Text(
                                            context.t('listingPhotosDown'),
                                          ),
                                        ),
                                      PopupMenuItem(
                                        value: _PhotoAction.remove,
                                        child: Text(
                                          context.t('listingPhotosRemove'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (index == 0)
                                PositionedDirectional(
                                  start: 0,
                                  end: 0,
                                  bottom: 0,
                                  child: ColoredBox(
                                    color: AppColors.green,
                                    child: Padding(
                                      padding: const EdgeInsets.all(3),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          context.t('listingPhotosCover'),
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        photos[index].caption.isEmpty
                            ? context.t('listingPhotosPosition', {
                                'position': index + 1,
                              })
                            : photos[index].caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              if (widget.canUpload && photos.length < 8)
                SizedBox(
                  width: 96,
                  child: Column(
                    children: [
                      SizedBox.square(
                        dimension: 96,
                        child: Material(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(
                            AppDimens.inputRadiusLarge,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: IconButton(
                            onPressed: _busy ? null : _add,
                            tooltip: context.t(
                              _pending == null
                                  ? 'listingPhotosAdd'
                                  : 'listingPhotosRetry',
                            ),
                            icon: Icon(
                              _pending == null
                                  ? Icons.add_photo_alternate_outlined
                                  : Icons.refresh,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.t(
                          _pending == null
                              ? 'listingPhotosAdd'
                              : 'listingPhotosRetry',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (photos.isEmpty && !widget.canUpload)
            Text(context.t('listingPhotosEmpty')),
        ],
      );
    },
  );
}

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/marketplace_listing_gallery_repository.dart';

String? _detectImageContentType(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  return null;
}

/// An owner's photo gallery editor: add from the device picker, see upload
/// progress, and delete. The lowest position is always the cover photo shown
/// on public cards (handoff section 13). Reordering isn't wired yet.
class OwnerListingGallery extends ConsumerStatefulWidget {
  const OwnerListingGallery({super.key, required this.propertyId});
  final String propertyId;

  @override
  ConsumerState<OwnerListingGallery> createState() => _OwnerListingGalleryState();
}

class _OwnerListingGalleryState extends ConsumerState<OwnerListingGallery> {
  List<ListingPhoto> _photos = [];
  final Map<String, Uint8List> _thumbnails = {};
  bool _loading = true;
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authControllerProvider.notifier);
      final gallery = await auth.authenticated(
        (account) => ListingGalleryRepository(account).listOwned(widget.propertyId),
      );
      if (!mounted) return;
      setState(() {
        _photos = gallery.items..sort((a, b) => a.position.compareTo(b.position));
        _loading = false;
      });
      unawaited(_loadThumbnails());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _loadThumbnails() async {
    final auth = ref.read(authControllerProvider.notifier);
    for (final photo in _photos) {
      if (_thumbnails.containsKey(photo.id)) continue;
      try {
        final bytes = await auth.authenticated(
          (account) => ListingGalleryRepository(account).readOwned(widget.propertyId, photo.id),
        );
        if (!mounted) return;
        setState(() => _thumbnails[photo.id] = bytes);
      } catch (_) {
        // A failed thumbnail fetch isn't fatal; the tile keeps its placeholder.
      }
    }
  }

  Future<void> _addPhoto() async {
    if (_busy) return;
    final picker = ImagePicker();
    XFile? file;
    try {
      file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 90);
    } catch (_) {
      _showError('photoUploadFailed');
      return;
    }
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final contentType = _detectImageContentType(bytes);
    if (contentType == null) {
      _showError('photoUploadFailed');
      return;
    }
    setState(() => _busy = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      final photo = await auth.authenticated(
        (account) => ListingGalleryRepository(account).add(widget.propertyId, bytes, contentType),
      );
      if (!mounted) return;
      setState(() => _photos = [..._photos, photo]..sort((a, b) => a.position.compareTo(b.position)));
      unawaited(_loadThumbnails());
      ref.invalidate(ownedListingsProvider);
      ref.invalidate(listingsProvider);
    } catch (_) {
      _showError('photoUploadFailed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePhoto(ListingPhoto photo) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      await auth.authenticated((account) => ListingGalleryRepository(account).remove(widget.propertyId, photo.id));
      if (!mounted) return;
      setState(() {
        _photos = _photos.where((p) => p.id != photo.id).toList();
        _thumbnails.remove(photo.id);
      });
      ref.invalidate(ownedListingsProvider);
      ref.invalidate(listingsProvider);
    } catch (_) {
      _showError('photoDeleteFailed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String key) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t(key))));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return ErrorState(message: '$_error', onRetry: _load);
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final photo in _photos) _PhotoTile(
          isCover: photo == _photos.first,
          thumbnail: _thumbnails[photo.id],
          busy: _busy,
          onDelete: () => _deletePhoto(photo),
        ),
        if (_photos.length < 8) _AddPhotoTile(busy: _busy, onTap: _addPhoto),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.isCover, required this.thumbnail, required this.busy, required this.onDelete});
  final bool isCover;
  final Uint8List? thumbnail;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
            child: Container(
              width: 96,
              height: 96,
              color: AppColors.segmentBg,
              child: thumbnail == null
                  ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                  : Image.memory(thumbnail!, fit: BoxFit.cover),
            ),
          ),
          if (isCover)
            Positioned(
              left: 4,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(999)),
                child: Text(context.t('coverPhotoLabel'), style: context.type.chip.copyWith(fontSize: 10, color: Colors.white)),
              ),
            ),
          Positioned(
            right: 4,
            top: 4,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: busy ? null : onDelete,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: busy ? null : onTap,
      borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
      child: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.add_a_photo_outlined, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

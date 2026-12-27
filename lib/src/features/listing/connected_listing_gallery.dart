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
import '../../data/repositories/listing_gallery_repository.dart';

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
  final Set<String> _failed = {};
  final Set<String> _pending = {};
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

  Future<void> _loadThumbnails({ListingPhoto? only}) async {
    final auth = ref.read(authControllerProvider.notifier);
    for (final photo in only == null ? _photos : [only]) {
      if (!mounted) return;
      if (_thumbnails.containsKey(photo.id) || !_pending.add(photo.id)) continue;
      try {
        final bytes = await auth.authenticated(
          (account) => ListingGalleryRepository(account).readOwned(widget.propertyId, photo.id),
        );
        if (!mounted || !_photos.contains(photo)) continue;
        setState(() => _thumbnails[photo.id] = bytes);
      } catch (_) {
        if (mounted && _photos.contains(photo)) setState(() => _failed.add(photo.id));
      } finally {
        _pending.remove(photo.id);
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(dialog.t('confirmRemoveListingPhoto')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(dialog.t('cancel'))),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(MaterialLocalizations.of(dialog).deleteButtonTooltip),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy || !_photos.contains(photo)) return;
    setState(() => _busy = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      await auth.authenticated((account) => ListingGalleryRepository(account).remove(widget.propertyId, photo.id));
      if (!mounted) return;
      setState(() {
        _photos = _photos.where((p) => p.id != photo.id).toList();
        _thumbnails.remove(photo.id);
        _failed.remove(photo.id);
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
      return ErrorState(onRetry: _load);
    }
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final photo in _photos) _PhotoTile(
          isCover: photo == _photos.first,
          thumbnail: _thumbnails[photo.id],
          failed: _failed.contains(photo.id),
          onRetry: () {
            setState(() {
              _failed.remove(photo.id);
              _thumbnails.remove(photo.id);
            });
            unawaited(_loadThumbnails(only: photo));
          },
          busy: _busy,
          onDelete: () => _deletePhoto(photo),
        ),
        if (_photos.length < 8) _AddPhotoTile(busy: _busy, onTap: _addPhoto),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.isCover,
    required this.thumbnail,
    required this.busy,
    required this.onDelete,
    required this.failed,
    required this.onRetry,
  });
  final bool failed;
  final VoidCallback onRetry;
  Widget _retry(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: IconButton(
      tooltip: context.t('retryListingPhoto'),
      icon: const Icon(Icons.refresh),
      onPressed: busy ? null : onRetry,
    ),
  );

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
              child: failed
                  ? _retry(context)
                  : thumbnail == null
                      ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                      : Image.memory(thumbnail!, fit: BoxFit.cover, errorBuilder: (context, _, _) => _retry(context)),
            ),
          ),
          // At the bottom, clear of the delete button's full tap area.
          if (isCover)
            PositionedDirectional(
              start: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(999)),
                child: Text(context.t('coverPhotoLabel'), style: context.type.chip.copyWith(fontSize: 12, color: Colors.white)),
              ),
            ),
          PositionedDirectional(
            end: 0,
            top: 0,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              onPressed: busy ? null : onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              // The dark disc and white ring stay visible on any photo.
              icon: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: const Icon(Icons.close, size: 16, color: Colors.white),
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
    return Semantics(
      button: true,
      enabled: !busy,
      label: context.t('addPhoto'),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
            border: Border.all(color: AppColors.inputBorder),
          ),
          child: Center(
            child: busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_a_photo_outlined, color: AppColors.textMuted),
          ),
        ),
      ),
    );
  }
}

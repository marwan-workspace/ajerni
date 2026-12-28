import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../data/repositories/connected_api.dart';

typedef EvidencePhotos = ({bool canUpload, List<({String id, int position})> items, List<String> pending});

/// Reads the real format from the file itself, never from its name.
String? photoContentType(Uint8List bytes) {
  bool startsWith(List<int> header) =>
      bytes.length >= header.length && listEquals(bytes.sublist(0, header.length), header);
  if (startsWith(const [255, 216, 255])) return 'image/jpeg';
  if (startsWith(const [137, 80, 78, 71, 13, 10, 26, 10])) return 'image/png';
  return null;
}

/// Private photos attached to an inspection or a repair request.
class PhotoEvidenceCard extends ConsumerStatefulWidget {
  final String title;
  final int sizeLimit;
  final bool compress;
  final Future<EvidencePhotos> Function() load;
  final Future<Uint8List> Function(String id) read;
  final Future<void> Function(Uint8List bytes, String type, String commandKey) add;
  final Future<void> Function(String id)? finish;
  const PhotoEvidenceCard({
    super.key,
    required this.title,
    required this.sizeLimit,
    this.compress = false,
    required this.load,
    required this.read,
    required this.add,
    this.finish,
  });

  @override
  ConsumerState<PhotoEvidenceCard> createState() => _PhotoEvidenceCardState();
}

class _PhotoEvidenceCardState extends ConsumerState<PhotoEvidenceCard> {
  EvidencePhotos? _photos;
  final _content = <String, Future<Uint8List>>{};
  ({Uint8List bytes, String type, String key})? _pending;
  bool _busy = false;
  String? _error;

  Future<void> _load() async {
    try {
      final photos = await ref.connected(widget.load);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) setState(() => _error = 'connectedAccountError');
    }
  }

  Future<void> _check() async {
    if (_busy || _photos == null) return;
    final photos = await ref.connected(widget.load);
    if (mounted && !_busy && photos.items.length != _photos!.items.length) setState(() => _photos = photos);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on FormatException {
      _pending = null;
      _error = 'evidencePhotoUnsupported';
    } on ConnectedApiException catch (error) {
      if (error.status < 500) _pending = null;
      _error = error.status == 400 ? 'evidencePhotoUnsupported' : 'connectedAccountError';
    } catch (_) {
      _error = 'connectedAccountError';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _load();
  }

  Future<void> _pick() => _run(() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
      maxWidth: widget.compress ? 1280 : null,
      maxHeight: widget.compress ? 1280 : null,
      imageQuality: widget.compress ? 72 : null,
    );
    if (file == null) return;
    if (await file.length() > widget.sizeLimit) throw const FormatException('Photo too large');
    final bytes = await file.readAsBytes();
    final type = photoContentType(bytes) ?? (throw const FormatException('Unsupported photo'));
    _pending = (bytes: bytes, type: type, key: newConnectedCommandKey());
    await _upload();
  });

  Future<void> _upload() async {
    final photo = _pending;
    if (photo == null) return;
    await ref.connected(() => widget.add(photo.bytes, photo.type, photo.key));
    _pending = null;
  }

  Future<Uint8List> _bytes(String id) => _content[id] ??= ref.connected(() => widget.read(id));

  void _view(String id) => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: AppColors.card,
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(child: _image(id, BoxFit.contain)),
    ),
  );

  Widget _image(String id, BoxFit fit) => FutureBuilder<Uint8List>(
    future: _bytes(id),
    builder: (context, snapshot) => snapshot.hasData
        ? Image.memory(snapshot.requireData, fit: fit)
        : ColoredBox(
            color: AppColors.segmentBg,
            child: SizedBox(
              height: 110,
              child: Icon(
                snapshot.hasError ? Icons.broken_image_outlined : Icons.image_outlined,
                color: AppColors.textMuted,
              ),
            ),
          ),
  );

  @override
  Widget build(BuildContext context) => LiveRefresh(onCheck: _check, child: _card(context));

  Widget _card(BuildContext context) {
    final photos = _photos;
    return ExpandableCard(
      icon: Icons.photo_library_outlined,
      title: widget.title,
      onExpansionChanged: (open) {
        if (open && _photos == null) _load();
      },
      children: [
        if (photos == null && _error == null) const BusyBar(),
        if (photos != null) ...[
          if (photos.items.isEmpty) Text(context.t('evidencePhotosEmpty'), style: context.type.small),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final photo in photos.items)
                Semantics(
                  button: true,
                  label: context.t('evidencePhotoNumber', {'number': photo.position}),
                  child: InkWell(
                    onTap: () => _view(photo.id),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(width: 92, height: 92, child: _image(photo.id, BoxFit.cover)),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (_busy) const BusyBar(),
        if (_error != null) ...[const SizedBox(height: 10), ErrorNote(_error!)],
        if (photos != null && widget.finish != null)
          for (final id in photos.pending)
            TextLinkButton(
              label: context.t('evidencePhotoFinish'),
              onPressed: _busy ? null : () => _run(() => ref.connected(() => widget.finish!(id))),
            ),
        if (photos != null && photos.canUpload) ...[
          const SizedBox(height: 12),
          SecondaryButton(
            label: context.t(_pending == null ? 'evidencePhotoAdd' : 'retry'),
            onPressed: _busy ? null : (_pending == null ? _pick : () => _run(_upload)),
          ),
        ],
      ],
    );
  }
}

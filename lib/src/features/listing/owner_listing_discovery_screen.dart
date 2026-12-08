import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/listing_discovery_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import 'listing_area_map.dart';

class OwnerListingDiscoveryScreen extends ConsumerWidget {
  const OwnerListingDiscoveryScreen({
    super.key,
    required this.actorId,
    required this.listingId,
  });
  final String actorId;
  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t('mapListingDiscovery'))),
    body: ref.watch(connectedAccountProvider)?.profile?.id == actorId
        ? _DiscoveryEditor(actorId: actorId, listingId: listingId)
        : Center(child: Text(context.t('connectedSignIn'))),
  );
}

class _DiscoveryEditor extends ConsumerStatefulWidget {
  const _DiscoveryEditor({required this.actorId, required this.listingId});
  final String actorId;
  final String listingId;

  @override
  ConsumerState<_DiscoveryEditor> createState() => _DiscoveryEditorState();
}

class _DiscoveryEditorState extends ConsumerState<_DiscoveryEditor> {
  final _neighborhood = TextEditingController();
  Set<String> _amenities = {};
  ListingMapPoint? _point;
  bool _publish = false;
  bool _loading = true;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _neighborhood.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final repository = ref.read(listingDiscoveryRepositoryProvider);
    try {
      final details = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => repository.read(widget.listingId));
      if (!mounted) return;
      setState(() {
        _neighborhood.text = details.neighborhood;
        _amenities = details.amenities;
        _point = details.pin;
        _publish = details.pin != null;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose() async {
    final point = await pickListingArea(
      context,
      initial: _point,
      publicPin: true,
    );
    if (mounted && point != null) setState(() => _point = point);
  }

  Future<void> _save() async {
    if (_saving ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
      return;
    }
    setState(() => _saving = true);
    final details = OwnedListingDiscovery(
      neighborhood: _neighborhood.text,
      amenities: Set.of(_amenities),
      pin: _publish ? _point : null,
    );
    final repository = ref.read(listingDiscoveryRepositoryProvider);
    try {
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() => repository.save(widget.listingId, details));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('connectedAccountError'))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return ErrorState(
        message: context.t('connectedAccountError'),
        onRetry: _load,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        TextField(
          controller: _neighborhood,
          enabled: !_saving,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: context.t('mapNeighborhood'),
            helperText: context.t('mapNeighborhoodHelp'),
          ),
        ),
        Text(context.t('amenities')),
        Wrap(
          spacing: 8,
          children: [
            for (final amenity in listingAmenities)
              FilterChip(
                label: Text(context.t('mapAmenity_$amenity')),
                selected: _amenities.contains(amenity),
                onSelected: _saving
                    ? null
                    : (selected) => setState(() {
                        if (selected) {
                          _amenities.add(amenity);
                        } else {
                          _amenities.remove(amenity);
                        }
                      }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _saving ? null : _choose,
          icon: const Icon(Icons.map_outlined),
          label: Text(
            context.t(_point == null ? 'mapChooseArea' : 'mapChangeArea'),
          ),
        ),
        SwitchListTile(
          value: _publish,
          title: Text(context.t('mapSharePin')),
          subtitle: Text(context.t('mapPublicPinHelp')),
          onChanged: !_saving && _point != null
              ? (value) => setState(() => _publish = value)
              : null,
        ),
        if (_saving) const LinearProgressIndicator(),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(context.t('save')),
        ),
      ],
    );
  }
}

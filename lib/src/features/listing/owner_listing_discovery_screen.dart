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
    this.canEdit = true,
  });
  final String actorId;
  final String listingId;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t('mapListingDiscovery'))),
    body: ref.watch(connectedAccountProvider)?.profile?.id == actorId
        ? _DiscoveryEditor(
            actorId: actorId,
            listingId: listingId,
            canEdit: canEdit,
          )
        : Center(child: Text(context.t('connectedSignIn'))),
  );
}

class _DiscoveryEditor extends ConsumerStatefulWidget {
  const _DiscoveryEditor({
    required this.actorId,
    required this.listingId,
    required this.canEdit,
  });
  final String actorId;
  final String listingId;
  final bool canEdit;

  @override
  ConsumerState<_DiscoveryEditor> createState() => _DiscoveryEditorState();
}

class _DiscoveryEditorState extends ConsumerState<_DiscoveryEditor> {
  final _neighborhood = TextEditingController();
  final _areaSqm = TextEditingController();
  Set<String> _amenities = {};
  ListingMapPoint? _point;
  String? _propertyType;
  int? _bedrooms;
  int? _bathrooms;
  bool _publish = false;
  bool _loading = true;
  bool _failed = false;
  bool _invalidSpecs = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _neighborhood.dispose();
    _areaSqm.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
      _invalidSpecs = false;
    });
    final repository = ref.read(listingDiscoveryRepositoryProvider);
    try {
      final (details, specs) = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(() async {
            final d = await repository.read(widget.listingId);
            final s = await repository.readSpecs(widget.listingId);
            return (d, s);
          });
      if (!mounted) return;
      setState(() {
        _neighborhood.text = details.neighborhood;
        _amenities = details.amenities;
        _point = details.pin;
        _publish = details.pin != null;
        _propertyType = specs.propertyType;
        _bedrooms = specs.bedrooms;
        _bathrooms = specs.bathrooms;
        _areaSqm.text = specs.areaSqm?.toString() ?? '';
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
    if (!widget.canEdit ||
        _saving ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
      return;
    }
    final specs = OwnedListingSpecs(
      bedrooms: _bedrooms,
      bathrooms: _bathrooms,
      areaSqm: OwnedListingSpecs.parseOptionalInt(_areaSqm.text),
      propertyType: _propertyType,
    );
    if (!specs.isValid) {
      setState(() => _invalidSpecs = true);
      return;
    }
    setState(() {
      _invalidSpecs = false;
      _saving = true;
    });
    final details = OwnedListingDiscovery(
      neighborhood: _neighborhood.text,
      amenities: Set.of(_amenities),
      pin: _publish ? _point : null,
    );
    final repository = ref.read(listingDiscoveryRepositoryProvider);
    try {
      await ref.read(connectedAccountProvider.notifier).runAuthenticated(
        () async {
          await repository.save(widget.listingId, details);
          await repository.saveSpecs(widget.listingId, specs);
        },
      );
      if (mounted) Navigator.pop(context, true);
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
    final theme = Theme.of(context);
    final editable = widget.canEdit && !_saving;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        TextField(
          controller: _neighborhood,
          enabled: editable,
          maxLength: 80,
          decoration: InputDecoration(
            labelText: context.t('mapNeighborhood'),
            helperText: context.t('mapNeighborhoodHelp'),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          context.t('ownerSpecsHeading'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          context.t('ownerSpecsOptionalHint'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String?>(
          initialValue: _propertyType,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('mapPropertyType')),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(context.t('specUnspecified')),
            ),
            for (final type in listingPropertyTypes)
              DropdownMenuItem<String?>(
                value: type,
                child: Text(context.t('mapPropertyType_$type')),
              ),
          ],
          onChanged: !editable
              ? null
              : (value) => setState(() => _propertyType = value),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                initialValue: _bedrooms,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.t('bedroomsLabel'),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(context.t('specUnspecified')),
                  ),
                  DropdownMenuItem<int?>(
                    value: 0,
                    child: Text(context.t('specStudio')),
                  ),
                  for (var count = 1; count <= 20; count++)
                    DropdownMenuItem<int?>(value: count, child: Text('$count')),
                ],
                onChanged: !editable
                    ? null
                    : (value) => setState(() => _bedrooms = value),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int?>(
                initialValue: _bathrooms,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.t('bathroomsLabel'),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(context.t('specUnspecified')),
                  ),
                  for (var count = 0; count <= 20; count++)
                    DropdownMenuItem<int?>(value: count, child: Text('$count')),
                ],
                onChanged: !editable
                    ? null
                    : (value) => setState(() => _bathrooms = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _areaSqm,
          enabled: editable,
          keyboardType: TextInputType.number,
          onChanged: (_) {
            if (_invalidSpecs) setState(() => _invalidSpecs = false);
          },
          decoration: InputDecoration(
            labelText: context.t('areaLabelField'),
            errorText: _invalidSpecs ? context.t('ownerInvalidSpecs') : null,
          ),
        ),
        const SizedBox(height: 16),
        Text(context.t('amenities')),
        Wrap(
          spacing: 8,
          children: [
            for (final amenity in listingAmenities)
              FilterChip(
                label: Text(context.t('mapAmenity_$amenity')),
                selected: _amenities.contains(amenity),
                onSelected: !editable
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
          onPressed: !editable ? null : _choose,
          icon: const Icon(Icons.map_outlined),
          label: Text(
            context.t(_point == null ? 'mapChooseArea' : 'mapChangeArea'),
          ),
        ),
        SwitchListTile(
          value: _publish,
          title: Text(context.t('mapSharePin')),
          subtitle: Text(context.t('mapPublicPinHelp')),
          onChanged: editable && _point != null
              ? (value) => setState(() => _publish = value)
              : null,
        ),
        if (_saving) const LinearProgressIndicator(),
        if (widget.canEdit)
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(context.t('save')),
          ),
      ],
    );
  }
}

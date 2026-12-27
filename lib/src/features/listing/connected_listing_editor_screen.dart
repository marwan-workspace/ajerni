import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo/listing_geo.dart';
import '../../core/geo/place_names.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/amenities.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/owner_listing_repository.dart';
import 'connected_listing_gallery.dart';
import '../../core/l10n/localized_numbers.dart';
import '../../data/repositories/jod.dart';

/// Create or edit an owner's draft (title/city/address/description/price)
/// plus its specs (type/bedrooms/bathrooms/area). Publishing and the other
/// lifecycle actions live on [ConnectedMyListingsScreen], not here, since
/// they apply to listings regardless of whether this editor is open.
class ConnectedListingEditorScreen extends ConsumerWidget {
  final String? listingId;
  const ConnectedListingEditorScreen({super.key, this.listingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The route can survive a session change or navigation to another draft.
    // Never transfer its address, photo state or pending draft ID.
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    return _DraftEditor(key: ValueKey((actor, listingId)), listingId: listingId);
  }
}

class _DraftEditor extends ConsumerStatefulWidget {
  const _DraftEditor({required super.key, this.listingId});
  final String? listingId;

  bool get isEditing => listingId != null;

  @override
  ConsumerState<_DraftEditor> createState() => _ConnectedListingEditorScreenState();
}

class _ConnectedListingEditorScreenState extends ConsumerState<_DraftEditor> {
  final _title = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _area = TextEditingController();
  /// The chosen Amman area, [_otherArea], or null while not chosen.
  String? _place;
  static const _otherArea = '';
  String _savedCity = '';
  bool _sharePin = false;
  String? _propertyType;
  int? _bedrooms;
  int? _bathrooms;
  Set<String> _amenities = {};
  OwnedDiscovery? _existingDiscovery;

  /// Remember a newly created draft id so if saving specs fails and the owner
  /// retries, we update the existing draft instead of creating a duplicate.
  String? _createdId;
  bool _loading = false;
  bool _saving = false;
  Object? _loadFailed;

  bool get _inAmman => placeName(_city.text, arabic: false) == 'Amman';

  String? get _effectiveId => widget.listingId ?? _createdId;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() {
      _loading = true;
      _loadFailed = null;
    });
    try {
      final auth = ref.read(authControllerProvider.notifier);
      final (listing, specs, discovery) = await auth.authenticated((account) async {
        final repo = OwnerListingRepository(account);
        final listing = await repo.get(widget.listingId!);
        final specs = await repo.readSpecs(widget.listingId!);
        final discovery = await repo.readDiscovery(widget.listingId!);
        return (listing, specs, discovery);
      });
      if (!mounted) return;
      _title.text = listing.title;
      _city.text = listing.city;
      _address.text = listing.addressLine;
      _description.text = listing.description;
      _price.text = listing.priceJod?.toString() ?? '';
      setState(() {
        _propertyType = specs.propertyType;
        _bedrooms = specs.bedrooms;
        _bathrooms = specs.bathrooms;
        _area.text = specs.areaSqm?.toString() ?? '';
        _existingDiscovery = discovery;
        final area = discovery.neighborhood;
        _savedCity = placeName(listing.city, arabic: false);
        _place = !_inAmman ? null : (area == null ? _otherArea : placeName(area, arabic: false));
        _sharePin = discovery.latitudeE2 != null && discovery.longitudeE2 != null;
        _amenities = discovery.amenities.toSet();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadFailed = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _city, _address, _description, _price, _area]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final price = parseJod(normalizeDecimalInput(_price.text));
    if (price == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('invalidPrice'))));
      return;
    }
    if (_inAmman && _place == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('chooseHomeArea'))));
      return;
    }
    final rawArea = _area.text.trim();
    int? areaSqm;
    if (rawArea.isNotEmpty) {
      areaSqm = parseArabicInt(rawArea);
      if (areaSqm == null || areaSqm < 10 || areaSqm > 10000) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('invalidArea'))));
        return;
      }
    }

    final draft = OwnerDraft(
      title: _title.text,
      city: _city.text,
      addressLine: _address.text,
      description: _description.text,
      priceJod: price,
    );
    final specs = OwnedSpecs(
      bedrooms: _bedrooms,
      bathrooms: _bathrooms,
      areaSqm: areaSqm,
      propertyType: _propertyType,
    );

    // Capture all parts of the same draft before the first request.
    final discovery = _discovery(sharePin: _sharePin);
    setState(() => _saving = true);
    try {
      final auth = ref.read(authControllerProvider.notifier);
      await auth.authenticated((account) async {
        final repo = OwnerListingRepository(account);
        final existingId = _effectiveId;
        final String id;
        if (existingId == null) {
          id = await repo.create(draft);
          _createdId = id;
        } else {
          id = existingId;
          await repo.update(id, draft);
        }
        await repo.saveSpecs(id, specs);
        await repo.saveDiscovery(id, discovery);
      });
      if (!mounted) return;
      ref.invalidate(ownedListingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('draftSaved'))));
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      final message = error is ConnectedApiException && error.status == 403
          ? context.t('ownerForbidden')
          : error is FormatException
              ? error.message
              : context.t('ownerActionFailed');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// An area is searchable independently of public map sharing.
  OwnedDiscovery _discovery({required bool sharePin}) {
    final saved = _existingDiscovery ?? const OwnedDiscovery(amenities: []);
    final next = saved.withAmenities(_amenities.toList());
    final city = placeName(_city.text, arabic: false);
    final area = !_inAmman || _place == _otherArea ? null : _place;
    final savedArea = saved.neighborhood == null ? null : placeName(saved.neighborhood!, arabic: false);
    final unchanged = city == _savedCity && (area == savedArea || !_inAmman);
    final kept = unchanged ? saved.neighborhood : area;
    if (!sharePin) return next.withPlace(kept, null);
    if (unchanged && saved.latitudeE2 != null && saved.longitudeE2 != null) return next;
    return next.withPlace(kept, approximatePin(area: area, city: city));
  }

  Widget _areaField(bool isAr) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      key: const ValueKey('home-area'),
      initialValue: _place,
      isExpanded: true,
      menuMaxHeight: 320,
      decoration: InputDecoration(
        labelText: context.t('homeAreaLabel'),
        helperText: context.t('homeAreaHint'),
        helperMaxLines: 2,
        prefixIcon: const Icon(Icons.place_outlined),
      ),
      items: [
        for (final name in {...ammanAreas, if (_place != null && _place != _otherArea) _place!})
          DropdownMenuItem(value: name, child: Text(placeName(name, arabic: isAr))),
        DropdownMenuItem(value: _otherArea, child: Text(context.t('homeAreaOther'))),
      ],
      onChanged: _saving ? null : (value) => setState(() {
        if (_place != value) _sharePin = false;
        _place = value;
      }),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t(widget.isEditing ? 'editListingTitle' : 'createListingTitle')),
      body: SafeArea(
        child: _loading
            ? const LogoLoadingView()
            : _loadFailed != null
                ? ErrorState(message: '$_loadFailed', onRetry: _loadExisting)
                : _form(context, isAr),
      ),
    );
  }

  Widget _form(BuildContext context, bool isAr) {
    return ListView(
      padding: const EdgeInsets.all(AppDimens.screenPadding),
      children: [
        Text(context.t('detailsStep'), style: context.type.cardTitleMedium),
        const SizedBox(height: 10),
        _field(context.t('titleLabel'), _title, icon: Icons.title_outlined),
        _field(context.t('cityLabel'), _city, icon: Icons.location_city_outlined),
        if (_inAmman || _city.text.trim().isEmpty) _areaField(isAr),
        if (_discovery(sharePin: true).latitudeE2 != null)
          SwitchListTile(
            key: const ValueKey('share-map-pin'),
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('shareMapPin')),
            subtitle: Text(context.t('shareMapPinHint')),
            value: _sharePin,
            onChanged: _saving ? null : (value) => setState(() => _sharePin = value),
          ),
        _field(context.t('addressLabel'), _address, icon: Icons.home_outlined, hint: context.t('addressLabelHint')),
        _field(context.t('descriptionLabel'), _description, maxLines: 4, icon: Icons.notes_outlined),
        const SizedBox(height: 20),
        Text(context.t('pricingStep'), style: context.type.cardTitleMedium),
        const SizedBox(height: 10),
        _field(context.t('priceLabelField'), _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), icon: Icons.payments_outlined),
        const SizedBox(height: 10),
        Text(context.t('specsSection'), style: context.type.cardTitleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: propertyTypes.map((t) {
            final selected = _propertyType == t;
            return _Chip(
              label: isAr ? propertyTypeLabelsAr[t]! : propertyTypeLabelsEn[t]!,
              selected: selected,
              onTap: () => setState(() => _propertyType = selected ? null : t),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('bedroomsLabel'), style: context.type.small),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [0, 1, 2, 3, 4].map((n) {
                      final selected = _bedrooms == n;
                      return _Chip(label: '$n', selected: selected, onTap: () => setState(() => _bedrooms = selected ? null : n));
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(context.t('bathroomsLabel'), style: context.type.small),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [1, 2, 3, 4].map((n) {
            final selected = _bathrooms == n;
            return _Chip(label: '$n', selected: selected, onTap: () => setState(() => _bathrooms = selected ? null : n));
          }).toList(),
        ),
        const SizedBox(height: 10),
        _field(context.t('areaLabelField'), _area, keyboardType: TextInputType.number, icon: Icons.square_foot_outlined),
        const SizedBox(height: 6),
        Text(context.t('amenitiesFilter'), style: context.type.cardTitleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: filterableAmenityKeys.map((key) {
            final selected = _amenities.contains(key);
            return _Chip(
              label: isAr ? amenityLabelsAr[key]! : amenityLabelsEn[key]!,
              selected: selected,
              onTap: () => setState(() {
                if (selected) {
                  _amenities.remove(key);
                } else {
                  _amenities.add(key);
                }
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text(context.t('photosSection'), style: context.type.cardTitleMedium),
        const SizedBox(height: 8),
        if (widget.listingId == null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(context.t('photosSaveDraftFirstHint'), style: context.type.small),
          )
        else
          OwnerListingGallery(propertyId: widget.listingId!),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: Listenable.merge([_title, _city, _address, _price]),
          builder: (context, _) => PrimaryButton(
            label: context.t('saveDraft'),
            onPressed: _saving ||
                    _title.text.trim().isEmpty ||
                    _city.text.trim().isEmpty ||
                    _address.text.trim().isEmpty ||
                    _price.text.trim().isEmpty
                ? null
                : _save,
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    String? hint,
    int maxLines = 1,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        enabled: !_saving,
        onChanged: (_) => setState(() {
          if (controller == _city) _sharePin = false;
        }),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? AppColors.green : AppColors.border),
        ),
        child: Text(label, style: context.type.chip.copyWith(fontSize: 14, color: selected ? Colors.white : AppColors.textMain)),
      ),
    );
  }
}

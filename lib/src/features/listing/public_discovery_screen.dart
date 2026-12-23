import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../core/widgets/ajerni_primitives.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/listing_discovery_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import '../communication/connected_messages_screen.dart';
import '../offer/connected_rental_offers_screen.dart';
import 'connected_listing_reports.dart';
import 'connected_listing_gallery.dart';
import 'connected_saved_searches_screen.dart';
import 'listing_comparison_screen.dart';
import 'listing_area_map.dart';
import 'listing_detail_summary.dart';
import 'listing_prices.dart';
import 'listing_search_interpreter.dart';
import 'public_listing_card.dart';
import 'search_filters_screen.dart';

class PublicDiscoveryScreen extends ConsumerStatefulWidget {
  const PublicDiscoveryScreen({
    super.key,
    this.explore = false,
    this.initialQuery = const PublicListingQuery(),
  });

  final bool explore;
  final PublicListingQuery initialQuery;

  @override
  ConsumerState<PublicDiscoveryScreen> createState() =>
      _PublicDiscoveryScreenState();
}

class _PublicDiscoveryScreenState extends ConsumerState<PublicDiscoveryScreen> {
  final _filtersBucket = PageStorageBucket();
  final _phrase = TextEditingController();
  final _city = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _neighborhood = TextEditingController();
  final _minArea = TextEditingController();
  final _maxArea = TextEditingController();
  final _amenities = <String>{};
  int? _minBedrooms;
  int? _minBathrooms;
  String? _propertyType;
  DiscoveryPurpose _purpose = DiscoveryPurpose.all;
  PublicListingQuery _applied = const PublicListingQuery();
  List<PublicListing> _items = [];
  String? _nextCursor;
  bool _loading = true;
  bool _failed = false;
  bool _invalid = false;
  bool _retryFirstPage = true;
  int _generation = 0;
  ListingRadius? _radius;
  String? _selectedMapListingId;
  bool _showMap = false;
  bool _filters = false;
  bool _searchOpen = false;
  Set<String> _inferredKeys = const {};
  List<String> _suggestionMessages = const [];

  @override
  void initState() {
    super.initState();
    _applied = widget.initialQuery;
    _filters =
        _applied.purpose != DiscoveryPurpose.all ||
        _applied.hasAreaFilters ||
        _applied.city.isNotEmpty;
    _purpose = _applied.purpose;
    _city.text = _applied.city;
    _min.text = _applied.min;
    _max.text = _applied.max;
    _neighborhood.text = _applied.neighborhood;
    _minArea.text = _applied.minAreaSqm?.toString() ?? '';
    _maxArea.text = _applied.maxAreaSqm?.toString() ?? '';
    _minBedrooms = _applied.minBedrooms;
    _minBathrooms = _applied.minBathrooms;
    _propertyType = _applied.propertyType;
    _amenities.addAll(_applied.amenities);
    _radius = _applied.radius;
    _load(reset: true);
  }

  @override
  void dispose() {
    _phrase.dispose();
    _city.dispose();
    _min.dispose();
    _max.dispose();
    _neighborhood.dispose();
    _minArea.dispose();
    _maxArea.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final generation = ++_generation;
    final cursor = reset ? null : _nextCursor;
    setState(() {
      _loading = true;
      _failed = false;
      _retryFirstPage = reset;
      if (reset) {
        _items = [];
        _nextCursor = null;
      }
    });
    try {
      final page = await ref
          .read(publicListingsRepositoryProvider)
          .browse(_applied, cursor: cursor);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = [..._items, ...page.items];
        _nextCursor = page.nextCursor;
        _loading = false;
        if (_selectedMapListingId != null &&
            !_items.any(
              (l) => l.id == _selectedMapListingId && l.hasPublicPin,
            )) {
          _selectedMapListingId = null;
        }
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  int? _parseOptionalInt(String raw) => OwnedListingSpecs.parseOptionalInt(raw);

  Future<void> _openFullScreenFilters() async {
    final result = await Navigator.of(context).push<ConnectedFilterResult>(
      MaterialPageRoute<ConnectedFilterResult>(
        builder: (_) => SearchFiltersScreen.connected(
          initialQuery: _draft(),
          initialPhrase: _phrase.text,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final q = result.query;
    setState(() {
      _phrase.text = result.phrase;
      _purpose = q.purpose;
      _city.text = q.city;
      _neighborhood.text = q.neighborhood;
      _min.text = q.min;
      _max.text = q.max;
      _minArea.text = q.minAreaSqm?.toString() ?? '';
      _maxArea.text = q.maxAreaSqm?.toString() ?? '';
      _minBedrooms = q.minBedrooms;
      _minBathrooms = q.minBathrooms;
      _propertyType = q.propertyType;
      _amenities
        ..clear()
        ..addAll(q.amenities);
      _radius = q.radius;
      _applied = q;
      _invalid = false;
    });
    _load(reset: true);
  }

  PublicListingQuery _draft() => PublicListingQuery(
    purpose: _purpose,
    city: _city.text.trim(),
    min: _min.text.trim(),
    max: _max.text.trim(),
    neighborhood: _neighborhood.text.trim(),
    amenities: Set.unmodifiable(_amenities),
    radius: _radius,
    minBedrooms: _minBedrooms,
    minBathrooms: _minBathrooms,
    minAreaSqm: _parseOptionalInt(_minArea.text),
    maxAreaSqm: _parseOptionalInt(_maxArea.text),
    propertyType: _propertyType,
  );

  void _suggestFilters() {
    final suggestion = interpretListingSearch(_phrase.text);
    final current = _draft();
    final filled = suggestion.fillEmpty(current);
    final inferred = <String>{
      if (current.purpose == DiscoveryPurpose.all &&
          filled.purpose != DiscoveryPurpose.all)
        'purpose',
      if (current.city.isEmpty && filled.city.isNotEmpty) 'city',
      if (current.neighborhood.isEmpty && filled.neighborhood.isNotEmpty)
        'neighborhood',
      if (current.min.isEmpty && filled.min.isNotEmpty) 'min',
      if (current.max.isEmpty && filled.max.isNotEmpty) 'max',
      if (current.propertyType == null && filled.propertyType != null)
        'propertyType',
      if (current.minBedrooms == null && filled.minBedrooms != null)
        'minBedrooms',
      if (current.minBathrooms == null && filled.minBathrooms != null)
        'minBathrooms',
      if (current.minAreaSqm == null && filled.minAreaSqm != null) 'minArea',
      if (current.maxAreaSqm == null && filled.maxAreaSqm != null) 'maxArea',
      for (final a in filled.amenities)
        if (!current.amenities.contains(a)) 'amenity:$a',
    };
    setState(() {
      _filters = true;
      _inferredKeys = inferred;
      _purpose = filled.purpose;
      _city.text = filled.city;
      _min.text = filled.min;
      _max.text = filled.max;
      _neighborhood.text = filled.neighborhood;
      _minBedrooms = filled.minBedrooms;
      _minBathrooms = filled.minBathrooms;
      _minArea.text = filled.minAreaSqm?.toString() ?? '';
      _maxArea.text = filled.maxAreaSqm?.toString() ?? '';
      _propertyType = filled.propertyType;
      _amenities
        ..clear()
        ..addAll(filled.amenities);
      _suggestionMessages = [
        for (final issue in suggestion.issues)
          switch (issue) {
            ListingSearchIssue.purpose => 'listingQueryAmbiguousPurpose',
            ListingSearchIssue.city => 'listingQueryAmbiguousCity',
            ListingSearchIssue.neighborhood =>
              'listingQueryAmbiguousNeighborhood',
            ListingSearchIssue.budget => 'listingQueryAmbiguousBudget',
          },
        if (suggestion.hasBudget &&
            filled.purpose == DiscoveryPurpose.all &&
            !suggestion.issues.contains(ListingSearchIssue.purpose))
          'listingQueryPurposeNeeded',
        if ((suggestion.purpose != null &&
                suggestion.purpose != filled.purpose) ||
            (suggestion.city != null && suggestion.city != filled.city) ||
            (suggestion.neighborhood != null &&
                suggestion.neighborhood != filled.neighborhood) ||
            ((current.min.isNotEmpty || current.max.isNotEmpty) &&
                suggestion.hasBudget &&
                (suggestion.min != filled.min ||
                    suggestion.max != filled.max)) ||
            !filled.amenities.containsAll(suggestion.amenities))
          'listingQueryKeptFilters',
      ];
      if (_suggestionMessages.isEmpty) {
        _suggestionMessages = [
          suggestion.hasFilters || suggestion.hasBudget
              ? 'listingQueryReady'
              : 'listingQueryEmpty',
        ];
      }
    });
  }

  Widget _activeConstraintChips(BuildContext context) {
    final chips = <Widget>[];
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;

    Widget chip(String keyId, String label, VoidCallback onRemove) {
      final isInferred = _inferredKeys.contains(keyId);
      return InputChip(
        key: ValueKey('active-filter-$keyId'),
        avatar: isInferred
            ? Icon(
                Icons.auto_awesome,
                size: 16,
                color: dark ? colors.primary : AppColors.green,
              )
            : null,
        label: Text(label),
        deleteButtonTooltipMessage: context.t('searchRemoveFilter', {
          'filter': label,
        }),
        onDeleted: () {
          setState(() {
            _inferredKeys = {..._inferredKeys}..remove(keyId);
            onRemove();
          });
          _apply();
        },
      );
    }

    if (_purpose != DiscoveryPurpose.all) {
      chips.add(
        chip(
          'purpose',
          context.t(
            _purpose == DiscoveryPurpose.rent ? 'publicRent' : 'publicSale',
          ),
          () {
            _purpose = DiscoveryPurpose.all;
            _min.clear();
            _max.clear();
          },
        ),
      );
    }
    if (_city.text.trim().isNotEmpty &&
        (_inferredKeys.contains('city') || _applied.city.isNotEmpty)) {
      chips.add(
        chip(
          'city',
          '${context.t('publicCity')}: ${_city.text.trim()}',
          _city.clear,
        ),
      );
    }
    if (_neighborhood.text.trim().isNotEmpty &&
        (_inferredKeys.contains('neighborhood') ||
            _applied.neighborhood.isNotEmpty)) {
      chips.add(
        chip(
          'neighborhood',
          '${context.t('mapNeighborhood')}: ${_neighborhood.text.trim()}',
          _neighborhood.clear,
        ),
      );
    }
    if (_min.text.trim().isNotEmpty) {
      chips.add(
        chip(
          'min',
          '${context.t('publicMinPrice')}: ${_min.text.trim()} ${context.t('unitJod')}',
          _min.clear,
        ),
      );
    }
    if (_max.text.trim().isNotEmpty) {
      chips.add(
        chip(
          'max',
          '${context.t('publicMaxPrice')}: ${_max.text.trim()} ${context.t('unitJod')}',
          _max.clear,
        ),
      );
    }
    if (_propertyType case final String type) {
      chips.add(
        chip(
          'propertyType',
          context.t('mapPropertyType_$type'),
          () => _propertyType = null,
        ),
      );
    }
    if (_minBedrooms case final int beds) {
      chips.add(
        chip(
          'minBedrooms',
          '$beds+ ${context.t('marketBeds')}',
          () => _minBedrooms = null,
        ),
      );
    }
    if (_minBathrooms case final int baths) {
      chips.add(
        chip(
          'minBathrooms',
          '$baths+ ${context.t('minBathroomsFilter')}',
          () => _minBathrooms = null,
        ),
      );
    }
    if (_minArea.text.trim().isNotEmpty) {
      chips.add(
        chip(
          'minArea',
          '≥ ${_minArea.text.trim()} ${context.t('unitSqm')}',
          _minArea.clear,
        ),
      );
    }
    if (_maxArea.text.trim().isNotEmpty) {
      chips.add(
        chip(
          'maxArea',
          '≤ ${_maxArea.text.trim()} ${context.t('unitSqm')}',
          _maxArea.clear,
        ),
      );
    }
    for (final amenity in _amenities) {
      chips.add(
        chip(
          'amenity:$amenity',
          context.t('mapAmenity_$amenity'),
          () => _amenities.remove(amenity),
        ),
      );
    }
    if (_radius case final ListingRadius r) {
      chips.add(
        chip(
          'radius',
          context.t('mapRadiusDistance', {'km': r.km}),
          () => _radius = null,
        ),
      );
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.t('searchActiveConstraints'),
                style: context.type.small.copyWith(fontWeight: FontWeight.w600),
              ),
              if (_inferredKeys.isNotEmpty)
                Text(
                  context.t('searchInferredBadge'),
                  style: context.type.small.copyWith(
                    color: dark ? colors.primary : AppColors.green,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: chips),
        ],
      ),
    );
  }

  Widget _naturalLanguageSearch() => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: Icon(
      Icons.auto_awesome_outlined,
      color: Theme.of(context).colorScheme.primary,
    ),
    title: Text(context.t('listingQueryTitle')),
    children: _phraseFields(),
  );

  List<Widget> _phraseFields() => [
    TextField(
      controller: _phrase,
      maxLength: 240,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _suggestFilters(),
      onChanged: (_) => setState(() => _suggestionMessages = const []),
      decoration: InputDecoration(
        labelText: context.t('listingQueryText'),
        border: const OutlineInputBorder(),
      ),
    ),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton(
          onPressed: _suggestFilters,
          child: Text(context.t('listingQuerySuggest')),
        ),
        if (_inferredKeys.isNotEmpty)
          FilledButton.tonalIcon(
            onPressed: _apply,
            icon: const Icon(Icons.search, size: 18),
            label: Text(context.t('searchApplySuggested')),
          ),
      ],
    ),
    Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final message in _suggestionMessages)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(context.t(message)),
            ),
        ],
      ),
    ),
    const SizedBox(height: 12),
  ];

  void _apply() {
    final query = _draft();
    setState(() => _invalid = !query.isValid);
    if (_invalid) return;
    FocusScope.of(context).unfocus();
    _applied = query;
    _load(reset: true);
  }

  Future<bool> _pickRadius() async {
    final center = await pickListingArea(
      context,
      initial: _radius?.center,
      publicPin: false,
    );
    if (mounted && center != null) {
      setState(() => _radius = ListingRadius(center, _radius?.km ?? 10));
      return true;
    }
    return false;
  }

  Widget _filterTitle(String key) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      context.t(key),
      style: context.type.cardTitleMedium.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );

  Widget _choice(String label, bool selected, VoidCallback toggle) {
    final colors = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.green,
      backgroundColor: context.surfaces.card,
      checkmarkColor: Colors.white,
      labelStyle: context.type.chip.copyWith(
        fontSize: 14,
        color: selected ? Colors.white : colors.onSurface,
      ),
      shape: const StadiumBorder(),
      side: BorderSide(
        color: selected ? AppColors.green : context.surfaces.borderSubtle,
      ),
      onSelected: (_) => setState(toggle),
    );
  }

  Widget _advancedFilters() => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 10),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    title: Text(context.t('mapFilters')),
    children: [
      _field(_neighborhood, 'mapNeighborhood'),
      _filterTitle('propertyTypeFilter'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final type in listingPropertyTypes)
            _choice(
              context.t('mapPropertyType_$type'),
              _propertyType == type,
              () => _propertyType = _propertyType == type ? null : type,
            ),
        ],
      ),
      _filterTitle('minBedroomsFilter'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final count in {0, 1, 2, 3, 4, 5, ?_minBedrooms})
            _choice(
              '$count+',
              _minBedrooms == count,
              () => _minBedrooms = _minBedrooms == count ? null : count,
            ),
        ],
      ),
      _filterTitle('minBathroomsFilter'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final count in {1, 2, 3, 4, ?_minBathrooms})
            _choice(
              '$count+',
              _minBathrooms == count,
              () => _minBathrooms = _minBathrooms == count ? null : count,
            ),
        ],
      ),
      _filterTitle('sizeFilter'),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _minArea,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _apply(),
              decoration: InputDecoration(
                labelText: context.t('mapMinAreaSqm'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _maxArea,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _apply(),
              decoration: InputDecoration(
                labelText: context.t('mapMaxAreaSqm'),
              ),
            ),
          ),
        ],
      ),
      _filterTitle('amenitiesFilter'),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final amenity in listingAmenities)
            _choice(
              context.t('mapAmenity_$amenity'),
              _amenities.contains(amenity),
              () {
                if (!_amenities.remove(amenity)) _amenities.add(amenity);
              },
            ),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _pickRadius,
            icon: const Icon(Icons.my_location),
            label: Text(context.t('mapChooseRadiusCenter')),
          ),
          if (_radius case final ListingRadius radius) ...[
            DropdownButton<int>(
              value: radius.km,
              items: [
                for (final km in {
                  5,
                  10,
                  25,
                  50,
                  100,
                  radius.km,
                }.toList()..sort())
                  DropdownMenuItem(
                    value: km,
                    child: Text(context.t('mapRadiusDistance', {'km': km})),
                  ),
              ],
              onChanged: (km) {
                if (km != null) {
                  setState(() => _radius = ListingRadius(radius.center, km));
                }
              },
            ),
            IconButton(
              tooltip: context.t('mapClearRadius'),
              onPressed: () => setState(() => _radius = null),
              icon: const Icon(Icons.clear),
            ),
          ],
        ],
      ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String key, {
    bool price = false,
  }) {
    return TextField(
      controller: controller,
      enabled: !price || _purpose != DiscoveryPurpose.all,
      textInputAction: TextInputAction.search,
      keyboardType: price
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      onSubmitted: (_) => _apply(),
      decoration: InputDecoration(
        filled: controller == _city,
        fillColor: Theme.of(context).brightness == Brightness.light
            ? AppColors.surfaceMuted
            : context.surfaces.raised,
        enabledBorder: controller == _city
            ? OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
                borderSide: BorderSide(color: context.surfaces.borderSubtle),
              )
            : null,
        focusedBorder: controller == _city
            ? OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimens.buttonRadiusPill),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
              )
            : null,
        labelText: context.t(key),
        prefixIcon: controller == _city
            ? const Icon(Icons.location_on_outlined)
            : null,
      ),
    );
  }

  void _toggleQuickFilter({
    DiscoveryPurpose? purpose,
    String? city,
    String? maxRent,
    String? amenity,
  }) {
    setState(() {
      if (purpose != null) {
        _purpose = _purpose == purpose ? DiscoveryPurpose.all : purpose;
        if (_purpose == DiscoveryPurpose.all) {
          _min.clear();
          _max.clear();
        }
      }
      if (city != null) {
        final same = _city.text.trim().toLowerCase() == city.toLowerCase();
        _city.text = same ? '' : city;
      }
      if (maxRent != null) {
        final active =
            _purpose == DiscoveryPurpose.rent && _max.text.trim() == maxRent;
        if (active) {
          _max.clear();
        } else {
          _purpose = DiscoveryPurpose.rent;
          _max.text = maxRent;
        }
      }
      if (amenity != null) {
        if (_amenities.contains(amenity)) {
          _amenities.remove(amenity);
        } else {
          _amenities.add(amenity);
        }
      }
    });
    _apply();
  }

  void _selectNeighborhood(String? neighborhood) {
    setState(() {
      final same =
          neighborhood != null &&
          _neighborhood.text.trim().toLowerCase() == neighborhood.toLowerCase();
      _neighborhood.text = same ? '' : (neighborhood ?? '');
    });
    _apply();
  }

  Widget _featuredCarousel(BuildContext context) {
    // Keep sparse listings in the full results. The highlights need a photo
    // or a neighborhood so shoppers can distinguish them at a glance.
    final featured = _items
        .where(
          (item) =>
              item.coverPhotoId != null ||
              (item.neighborhood?.trim().isNotEmpty ?? false),
        )
        .take(6)
        .toList();
    if (featured.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                context.t('marketplaceFeaturedHeading'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(16) > 16 ? 276 : 242,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: featured.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (_, index) =>
                FeaturedListingCard(listing: featured[index]),
          ),
        ),
      ],
    );
  }

  Widget _neighborhoodStrip(BuildContext context) {
    final districts = <String>{
      for (final item in _items)
        if (item.neighborhood != null && item.neighborhood!.trim().isNotEmpty)
          item.neighborhood!.trim(),
    }.toList();
    if (districts.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final active = _applied.neighborhood.trim().toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          context.t('marketplaceExploreDistricts'),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              QuickFilterChip(
                label: context.t('marketplaceAllDistricts'),
                selected: active.isEmpty,
                onSelected: () => _selectNeighborhood(null),
              ),
              for (final district in districts) ...[
                const SizedBox(width: 8),
                QuickFilterChip(
                  label: district,
                  icon: Icons.place_outlined,
                  selected: active == district.toLowerCase(),
                  onSelected: () => _selectNeighborhood(district),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickFilterBar(BuildContext context) {
    final rentSelected = _applied.purpose == DiscoveryPurpose.rent;
    final furnishedSelected = _applied.amenities.contains('furnished');
    final under400Selected =
        _applied.purpose == DiscoveryPurpose.rent &&
        _applied.max.trim() == '400';
    final parkingSelected = _applied.amenities.contains('parking');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          QuickFilterChip(
            label: context.t('publicRent'),
            icon: Icons.key_outlined,
            selected: rentSelected,
            onSelected: () =>
                _toggleQuickFilter(purpose: DiscoveryPurpose.rent),
          ),
          const SizedBox(width: 8),
          QuickFilterChip(
            label: context.t('publicSale'),
            icon: Icons.sell_outlined,
            selected: _applied.purpose == DiscoveryPurpose.sale,
            onSelected: () =>
                _toggleQuickFilter(purpose: DiscoveryPurpose.sale),
          ),
          const SizedBox(width: 8),
          QuickFilterChip(
            label: context.t('mapAmenity_furnished'),
            icon: Icons.chair_outlined,
            selected: furnishedSelected,
            onSelected: () => _toggleQuickFilter(amenity: 'furnished'),
          ),
          const SizedBox(width: 8),
          QuickFilterChip(
            label: context.t('marketplaceQuickUnder400'),
            icon: Icons.payments_outlined,
            selected: under400Selected,
            onSelected: () => _toggleQuickFilter(maxRent: '400'),
          ),
          const SizedBox(width: 8),
          QuickFilterChip(
            label: context.t('mapAmenity_parking'),
            icon: Icons.local_parking_outlined,
            selected: parkingSelected,
            onSelected: () => _toggleQuickFilter(amenity: 'parking'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final profile = ref.watch(connectedAccountProvider)?.profile;
    final pins = _items.where((listing) => listing.hasPublicPin).length;
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final narrow =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final expanded = _filters;
    final home = !widget.explore;
    final activeFilters = [
      _applied.city.isNotEmpty,
      _applied.purpose != DiscoveryPurpose.all,
      _applied.min.isNotEmpty,
      _applied.max.isNotEmpty,
      _applied.neighborhood.isNotEmpty,
      _applied.amenities.isNotEmpty,
      _applied.radius != null,
      _applied.minBedrooms != null,
      _applied.minBathrooms != null,
      _applied.minAreaSqm != null,
      _applied.maxAreaSqm != null,
      _applied.propertyType != null,
    ].where((active) => active).length;
    final rows = _showMap
        ? 0
        : wide
        ? (_items.length + 1) ~/ 2
        : _items.length;
    return Scaffold(
      bottomNavigationBar: const ListingComparisonAction(),
      appBar: AppBar(
        titleSpacing: AppDimens.screenPadding,
        leading: !home && profile != null
            ? BackButton(onPressed: () => context.go('/browse'))
            : null,
        title: Row(
          children: [
            if (home) ...[
              const Icon(Icons.location_on_outlined, size: 16),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                home
                    ? context.t('publicDiscoveryTitle')
                    : context.t('navExplore'),
                style: home
                    ? context.type.small.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.brightness == Brightness.light
                            ? AppColors.rustText
                            : colors.onSurfaceVariant,
                      )
                    : null,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.explore && !_loading && _items.isNotEmpty) ...[
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaces.raised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: surfaces.borderSubtle),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    context.t('marketplaceResultsCount', {
                      'count': _items.length,
                    }),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (profile != null && home)
            IconButton(
              tooltip: context.t('navExplore'),
              onPressed: () => context.go('/browse?explore=1'),
              icon: const Icon(Icons.explore_outlined),
            ),
          if (profile != null)
            IconButton(
              tooltip: context.t('connectedFavoritesTitle'),
              onPressed: () => context.push('/browse/account/saved'),
              icon: const Icon(Icons.bookmark_border),
            ),
          IconButton(
            tooltip: context.t('publicChangeLanguage'),
            onPressed: () =>
                ref.read(localeControllerProvider.notifier).toggle(),
            icon: const Icon(Icons.translate),
          ),
          if (profile != null && home)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Tooltip(
                message: context.t('notificationsTitle'),
                child: GlassCircle(
                  tint: surfaces.raised,
                  tintOpacity: 1,
                  onTap: () => context.push('/browse/account/notifications'),
                  child: Icon(
                    Icons.notifications_none,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: ListView.builder(
              key: PageStorageKey(widget.explore),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              itemCount: rows + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return PageStorage(
                    bucket: _filtersBucket,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (home) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Material(
                                  color: theme.brightness == Brightness.light
                                      ? AppColors.surfaceMuted
                                      : surfaces.raised,
                                  shape: StadiumBorder(
                                    side: BorderSide(
                                      color: surfaces.borderSubtle,
                                    ),
                                  ),
                                  child: InkWell(
                                    customBorder: const StadiumBorder(),
                                    onTap: () => setState(
                                      () => _searchOpen = !_searchOpen,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: AppDimens.inputHeight,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.search,
                                              color: colors.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                context.t('listingQueryTitle'),
                                                style: context.type.body
                                                    .copyWith(
                                                      color: colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Badge(
                                isLabelVisible: activeFilters > 0,
                                child: IconButton.filled(
                                  tooltip: context.t('marketplaceFilters'),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size.square(
                                      AppDimens.iconButtonSize,
                                    ),
                                    backgroundColor: AppColors.green,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.tune, size: 18),
                                  onPressed: () =>
                                      setState(() => _filters = !_filters),
                                ),
                              ),
                            ],
                          ),
                          if (_searchOpen) ...[
                            const SizedBox(height: 12),
                            ..._phraseFields(),
                          ],
                          if (profile?.isLessor == true)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                onPressed: () =>
                                    context.push('/browse/account/listings'),
                                icon: const Icon(Icons.apartment),
                                label: Text(context.t('myListings')),
                              ),
                            ),
                        ],
                        if (!home || expanded) ...[
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: surfaces.card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: surfaces.borderSubtle),
                              boxShadow: theme.brightness == Brightness.dark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.04,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (!home) _naturalLanguageSearch(),
                                  if (narrow) ...[
                                    _field(_city, 'publicCity'),
                                    const SizedBox(height: 10),
                                  ] else
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: _field(_city, 'publicCity'),
                                        ),
                                        const SizedBox(width: 10),
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(
                                              0,
                                              AppDimens.inputHeight,
                                            ),
                                            shape: const StadiumBorder(),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                            ),
                                          ),
                                          onPressed: _apply,
                                          icon: const Icon(Icons.search),
                                          label: Text(context.t('search')),
                                        ),
                                      ],
                                    ),
                                  if (expanded) ...[
                                    const SizedBox(height: 12),
                                    DropdownButtonFormField<DiscoveryPurpose>(
                                      key: ValueKey(_purpose),
                                      initialValue: _purpose,
                                      isExpanded: true,
                                      itemHeight: null,
                                      decoration: InputDecoration(
                                        labelText: context.t('publicPurpose'),
                                        border: const OutlineInputBorder(),
                                      ),
                                      items: [
                                        DropdownMenuItem(
                                          value: DiscoveryPurpose.all,
                                          child: Text(
                                            context.t('publicAllPurposes'),
                                          ),
                                        ),
                                        DropdownMenuItem(
                                          value: DiscoveryPurpose.rent,
                                          child: Text(context.t('publicRent')),
                                        ),
                                        DropdownMenuItem(
                                          value: DiscoveryPurpose.sale,
                                          child: Text(context.t('publicSale')),
                                        ),
                                      ],
                                      onChanged: (purpose) {
                                        if (purpose == null) return;
                                        setState(() => _purpose = purpose);
                                        if (purpose == DiscoveryPurpose.all) {
                                          _min.clear();
                                          _max.clear();
                                        }
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: [
                                        SizedBox(
                                          width: 160,
                                          child: _field(
                                            _min,
                                            'publicMinPrice',
                                            price: true,
                                          ),
                                        ),
                                        SizedBox(
                                          width: 160,
                                          child: _field(
                                            _max,
                                            'publicMaxPrice',
                                            price: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                    _advancedFilters(),
                                  ],
                                  if (_invalid)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 8,
                                        bottom: 4,
                                      ),
                                      child: Text(
                                        context.t('mapInvalidFilters'),
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                    ),
                                  if (narrow)
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size.fromHeight(
                                            48,
                                          ),
                                        ),
                                        onPressed: _apply,
                                        icon: const Icon(Icons.search),
                                        label: Text(context.t('search')),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _quickFilterBar(context),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (!home)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        shape: const StadiumBorder(),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () =>
                                          setState(() => _filters = !_filters),
                                      icon: Badge(
                                        isLabelVisible: activeFilters > 0,
                                        label: Text('$activeFilters'),
                                        child: Icon(
                                          expanded
                                              ? Icons.expand_less
                                              : Icons.expand_more,
                                        ),
                                      ),
                                      label: Text(
                                        context.t(
                                          expanded
                                              ? 'collapseSearchFields'
                                              : 'expandSearchFields',
                                        ),
                                      ),
                                    ),
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                      'open-advanced-filters',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      shape: const StadiumBorder(),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: _openFullScreenFilters,
                                    icon: const Icon(
                                      Icons.tune_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.t('advancedSearchFilters'),
                                    ),
                                  ),
                                  if (expanded || activeFilters > 0)
                                    TextButton(
                                      onPressed: _clear,
                                      child: Text(
                                        context.t('marketplaceClear'),
                                      ),
                                    ),
                                  if (profile != null)
                                    TextButton.icon(
                                      onPressed:
                                          _loading ||
                                              _failed ||
                                              _applied.hasAreaFilters
                                          ? null
                                          : () async {
                                              final saved =
                                                  await showSavedSearchForm(
                                                    context,
                                                    ref,
                                                    _applied,
                                                  );
                                              if (context.mounted &&
                                                  saved == true) {
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      context.t(
                                                        'savedSearchRecorded',
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                      icon: const Icon(
                                        Icons.bookmark_add_outlined,
                                      ),
                                      label: Text(context.t('savedSearchSave')),
                                    ),
                                ],
                              ),
                              if (!home)
                                SegmentedButton<bool>(
                                  showSelectedIcon: false,
                                  style: SegmentedButton.styleFrom(
                                    backgroundColor: surfaces.raised,
                                    foregroundColor: colors.onSurfaceVariant,
                                    selectedBackgroundColor: colors.primary,
                                    selectedForegroundColor: colors.onPrimary,
                                    side: BorderSide.none,
                                  ),
                                  segments: [
                                    ButtonSegment(
                                      value: false,
                                      label: Text(context.t('mapShowList')),
                                      icon: const Icon(Icons.view_list),
                                    ),
                                    ButtonSegment(
                                      value: true,
                                      label: Text(context.t('mapShowMap')),
                                      icon: const Icon(Icons.map_outlined),
                                    ),
                                  ],
                                  selected: {_showMap},
                                  onSelectionChanged: (selection) => setState(
                                    () => _showMap = selection.single,
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (home)
                          Padding(
                            padding: const EdgeInsets.only(top: 20, bottom: 8),
                            child: Wrap(
                              runSpacing: 8,
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                if (!_loading && !_failed)
                                  Text(
                                    context.t('homesCount', {
                                      'n': _items.length,
                                    }),
                                    style: context.type.sectionHeading.copyWith(
                                      color: colors.onSurface,
                                    ),
                                  ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: SegmentedToggle(
                                    labels: [
                                      context.t('mapShowList'),
                                      context.t('mapShowMap'),
                                    ],
                                    selectedIndex: _showMap ? 1 : 0,
                                    onChanged: (i) =>
                                        setState(() => _showMap = i == 1),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_applied.hasAreaFilters && profile != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4, bottom: 4),
                            child: Text(
                              context.t('mapSavedSearchHelp'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        _activeConstraintChips(context),
                        if (_showMap) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 320,
                            child: ListingAreaMap(
                              listings: _items,
                              radius: _applied.radius,
                              selectedListingId: _selectedMapListingId,
                              loading: _loading,
                              onSelectListing: (listing) => setState(
                                () => _selectedMapListingId = listing.id,
                              ),
                              onSearchViewport: (area) {
                                setState(() => _radius = area);
                                _apply();
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  if (await _pickRadius() && mounted) _apply();
                                },
                                icon: const Icon(Icons.my_location, size: 18),
                                label: Text(context.t('mapChooseRadiusCenter')),
                              ),
                              for (final km in const [5, 10, 25, 50])
                                ChoiceChip(
                                  label: Text(
                                    context.t('mapRadiusDistance', {'km': km}),
                                  ),
                                  selected: _applied.radius?.km == km,
                                  onSelected: (_) {
                                    final center =
                                        _radius?.center ??
                                        _items
                                            .where((l) => l.hasPublicPin)
                                            .firstOrNull
                                            ?.mapPin ??
                                        const ListingMapPoint(3196, 3592);
                                    setState(() {
                                      _radius = _applied.radius?.km == km
                                          ? null
                                          : ListingRadius(center, km);
                                    });
                                    _apply();
                                  },
                                ),
                              if (_applied.radius case final ListingRadius r)
                                InputChip(
                                  deleteButtonTooltipMessage: context.t(
                                    'mapClearRadius',
                                  ),
                                  label: Text(
                                    context.t('mapRadiusDistance', {
                                      'km': r.km,
                                    }),
                                  ),
                                  onDeleted: () {
                                    setState(() => _radius = null);
                                    _apply();
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.t('mapPinCoverage', {
                              'mapped': pins,
                              'total': _items.length,
                            }),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 15,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  context.t('mapApproximateNotice'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_items.any((l) => l.hasPublicPin))
                            _mapPreviewStrip(context),
                        ] else if (!widget.explore && !_loading && !narrow) ...[
                          _featuredCarousel(context),
                          if (wide) _neighborhoodStrip(context),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  );
                }
                if (index == rows + 1) {
                  return Column(
                    children: [
                      if (_loading && _items.isEmpty)
                        const ConnectedListingListSkeleton()
                      else if (_loading)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (_failed)
                        ErrorState(
                          message: context.t('publicLoadError'),
                          onRetry: () => _load(reset: _retryFirstPage),
                        ),
                      if (!_loading && !_failed && _items.isEmpty)
                        EmptyState(
                          icon: Icons.search_off,
                          title: context.t('noResultsTitle'),
                        ),
                      if (!_loading && !_failed && _nextCursor != null)
                        OutlinedButton(
                          onPressed: () => _load(reset: false),
                          child: Text(context.t('publicLoadMore')),
                        ),
                    ],
                  );
                }
                final first = (index - 1) * (wide ? 2 : 1);
                if (!wide) {
                  final card = PublicListingCard(
                    key: ValueKey(_items[first].id),
                    listing: _items[first],
                  );
                  if (first == 0 && home && !_showMap && !_loading && !narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        card,
                        _neighborhoodStrip(context),
                        const SizedBox(height: 16),
                      ],
                    );
                  }
                  return card;
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: PublicListingCard(listing: _items[first])),
                    const SizedBox(width: 16),
                    Expanded(
                      child: first + 1 < _items.length
                          ? PublicListingCard(listing: _items[first + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _mapPreviewStrip(BuildContext context) {
    final mapped = _items
        .where((item) => item.hasPublicPin)
        .toList(growable: false);
    if (mapped.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final locale = Localizations.localeOf(context);
    final selectedId = _selectedMapListingId ?? mapped.first.id;
    final ordered = [
      ...mapped.where((l) => l.id == selectedId),
      ...mapped.where((l) => l.id != selectedId),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < ordered.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Builder(
                  builder: (context) {
                    final listing = ordered[i];
                    final isSelected = listing.id == selectedId;
                    final title = splitBilingualTitle(
                      listing.title,
                      locale,
                    ).primary;
                    final location = [listing.neighborhood, listing.city]
                        .nonNulls
                        .join(' · ');
                    return SizedBox(
                      width: 280,
                      child: Material(
                        key: ValueKey('map-preview-${listing.id}'),
                        color: surfaces.card,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: isSelected
                                ? colors.primary
                                : surfaces.borderSubtle,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: InkWell(
                          onTap: () {
                            if (isSelected) {
                              context.push(
                                '/browse/${Uri.encodeComponent(listing.id)}',
                              );
                            } else {
                              setState(
                                () => _selectedMapListingId = listing.id,
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    ListingSaveAction(listingId: listing.id),
                                  ],
                                ),
                                if (location.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ListingPrices(
                                        listing: listing,
                                        emphasizeAmount: true,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => context.push(
                                        '/browse/${Uri.encodeComponent(listing.id)}',
                                      ),
                                      child: Text(context.t('mapOpenDetails')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _clear() {
    for (final field in [
      _city,
      _min,
      _max,
      _phrase,
      _neighborhood,
      _minArea,
      _maxArea,
    ]) {
      field.clear();
    }
    _radius = null;
    _selectedMapListingId = null;
    _inferredKeys = const {};
    _minBedrooms = null;
    _minBathrooms = null;
    _propertyType = null;
    _purpose = DiscoveryPurpose.all;
    _amenities.clear();
    _suggestionMessages = const [];
    _apply();
  }
}

class PublicListingDetailScreen extends ConsumerWidget {
  const PublicListingDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final canSignIn = ref.watch(connectedAuthConfigProvider).isEnabled;
    final data = ref.watch(publicListingProvider(id));
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final listing = data.asData?.value;
    final compact =
        MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;

    Widget? primaryAction;
    if (listing != null) {
      if (canSignIn && account == null) {
        primaryAction = FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          onPressed: () => context.push('/browse/account'),
          icon: const Icon(Icons.login),
          label: Text(context.t('connectedSignIn')),
        );
      } else if (account?.profile != null) {
        final contact = ConnectedContactButton(listingId: id);
        final offer = ConnectedOfferButton(listing: listing);
        primaryAction = listing.purpose == PublicListingPurpose.sale
            ? contact
            : compact
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [contact, const SizedBox(height: 8), offer],
              )
            : Row(
                children: [
                  Expanded(child: contact),
                  const SizedBox(width: 12),
                  Expanded(child: offer),
                ],
              );
      }
    }

    return Scaffold(
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListingComparisonAction(),
          if (primaryAction != null)
            if (theme.brightness == Brightness.light)
              StickyActionBar(child: primaryAction)
            else
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: primaryAction,
                ),
              ),
        ],
      ),
      body: data.when(
        loading: () => Scaffold(
          appBar: AppBar(title: Text(context.t('publicListingDetails'))),
          body: const ConnectedListingDetailSkeleton(),
        ),
        error: (_, _) => Scaffold(
          appBar: AppBar(title: Text(context.t('publicListingDetails'))),
          body: Center(
            child: ErrorState(
              message: context.t('publicLoadError'),
              onRetry: () => ref.invalidate(publicListingProvider(id)),
            ),
          ),
        ),
        data: (listing) => listing == null
            ? Scaffold(
                appBar: AppBar(title: Text(context.t('publicListingDetails'))),
                body: Center(
                  child: EmptyState(
                    icon: Icons.home_work_outlined,
                    title: context.t('publicListingUnavailable'),
                  ),
                ),
              )
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          ColoredBox(
                            color: surfaces.card,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppDimens.screenPadding,
                                8,
                                AppDimens.screenPadding,
                                14,
                              ),
                              child: Row(
                                children: [
                                  GlassCircle(
                                    tint: surfaces.raised,
                                    tintOpacity: 1,
                                    child: const BackButton(),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      context.t('detailsTitle'),
                                      style: context.type.cardTitleMedium
                                          .copyWith(
                                            fontSize: 18,
                                            color: colors.onSurface,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Stack(
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 80,
                                ),
                                child: Column(
                                  children: [
                                    if (listing.coverPhotoId == null)
                                      ArchitecturalPatternBand(
                                        minHeight: 154,
                                        child: Center(
                                          child: Icon(
                                            Icons.apartment_outlined,
                                            size: 36,
                                            color: colors.primary,
                                          ),
                                        ),
                                      ),
                                    PublicListingGallery(listingId: id),
                                  ],
                                ),
                              ),
                              if (account?.profile != null)
                                PositionedDirectional(
                                  top: 10,
                                  end: 10,
                                  child: ListingSaveAction(listingId: id),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenPadding,
                      20,
                      AppDimens.screenPadding,
                      28,
                    ),
                    sliver: SliverList.list(
                      children: [
                        ListingDetailSummary(listing: listing),
                        const SizedBox(height: 16),
                        if (account?.profile != null)
                          ConnectedSaveListingButton(listingId: id),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ListingComparisonChip(listingId: id),
                        ),
                        if (listing.hasPublicPin) ...[
                          const SizedBox(height: 20),
                          Text(
                            context.t('marketplaceArea'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: SizedBox(
                              height: 240,
                              child: ListingAreaMap(listings: [listing]),
                            ),
                          ),
                        ],
                        if (account?.profile != null) ...[
                          const SizedBox(height: 12),
                          ConnectedReportListingButton(propertyId: id),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

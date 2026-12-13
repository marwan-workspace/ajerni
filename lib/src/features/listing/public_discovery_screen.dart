import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import '../communication/connected_messages_screen.dart';
import '../offer/connected_rental_offers_screen.dart';
import 'connected_listing_reports.dart';
import 'connected_listing_gallery.dart';
import 'connected_saved_searches_screen.dart';
import 'listing_comparison_screen.dart';
import 'listing_area_map.dart';
import 'listing_prices.dart';
import 'listing_search_interpreter.dart';

class PublicDiscoveryScreen extends ConsumerStatefulWidget {
  const PublicDiscoveryScreen({
    super.key,
    this.initialQuery = const PublicListingQuery(),
  });

  final PublicListingQuery initialQuery;

  @override
  ConsumerState<PublicDiscoveryScreen> createState() =>
      _PublicDiscoveryScreenState();
}

class _PublicDiscoveryScreenState extends ConsumerState<PublicDiscoveryScreen> {
  final _phrase = TextEditingController();
  final _city = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _neighborhood = TextEditingController();
  final _amenities = <String>{};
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
  bool _showMap = false;
  List<String> _suggestionMessages = const [];

  @override
  void initState() {
    super.initState();
    _applied = widget.initialQuery;
    _purpose = _applied.purpose;
    _city.text = _applied.city;
    _min.text = _applied.min;
    _max.text = _applied.max;
    _neighborhood.text = _applied.neighborhood;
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
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  PublicListingQuery _draft() => PublicListingQuery(
    purpose: _purpose,
    city: _city.text.trim(),
    min: _min.text.trim(),
    max: _max.text.trim(),
    neighborhood: _neighborhood.text.trim(),
    amenities: Set.unmodifiable(_amenities),
    radius: _radius,
  );

  void _suggestFilters() {
    final suggestion = interpretListingSearch(_phrase.text);
    final current = _draft();
    final filled = suggestion.fillEmpty(current);
    setState(() {
      _purpose = filled.purpose;
      _city.text = filled.city;
      _min.text = filled.min;
      _max.text = filled.max;
      _neighborhood.text = filled.neighborhood;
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

  Widget _naturalLanguageSearch() => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text(context.t('listingQueryTitle')),
    children: [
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
      OutlinedButton(
        onPressed: _suggestFilters,
        child: Text(context.t('listingQuerySuggest')),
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
    ],
  );

  void _apply() {
    final query = _draft();
    setState(() => _invalid = !query.isValid);
    if (_invalid) return;
    FocusScope.of(context).unfocus();
    _applied = query;
    _load(reset: true);
  }

  Future<void> _pickRadius() async {
    final center = await pickListingArea(
      context,
      initial: _radius?.center,
      publicPin: false,
    );
    if (mounted && center != null) {
      setState(() => _radius = ListingRadius(center, _radius?.km ?? 10));
    }
  }

  Widget _advancedFilters() => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: 10),
    title: Text(context.t('mapFilters')),
    children: [
      _field(_neighborhood, 'mapNeighborhood'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final amenity in listingAmenities)
            FilterChip(
              selected: _amenities.contains(amenity),
              label: Text(context.t('mapAmenity_$amenity')),
              onSelected: (selected) => setState(() {
                if (selected) {
                  _amenities.add(amenity);
                } else {
                  _amenities.remove(amenity);
                }
              }),
            ),
        ],
      ),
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
        labelText: context.t(key),
        border: const OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pins = _items.where((listing) => listing.mapPin != null).length;
    return Scaffold(
      backgroundColor: AppColors.sand,
      bottomNavigationBar: const ListingComparisonAction(),
      appBar: AppBar(
        title: Text(context.t('publicDiscoveryTitle')),
        actions: [
          if (ref.watch(connectedAuthConfigProvider).isEnabled)
            IconButton(
              tooltip: context.t('connectedAccountTitle'),
              onPressed: () => context.push('/browse/account'),
              icon: const Icon(Icons.person_outline),
            ),
          IconButton(
            tooltip: context.t('publicChangeLanguage'),
            onPressed: () =>
                ref.read(localeControllerProvider.notifier).toggle(),
            icon: const Icon(Icons.translate),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _naturalLanguageSearch(),
                  _field(_city, 'publicCity'),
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
                        child: Text(context.t('publicAllPurposes')),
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
                        child: _field(_min, 'publicMinPrice', price: true),
                      ),
                      SizedBox(
                        width: 160,
                        child: _field(_max, 'publicMaxPrice', price: true),
                      ),
                    ],
                  ),
                  _advancedFilters(),
                  if (_invalid)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        context.t('mapInvalidFilters'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _apply,
                    child: Text(context.t('search')),
                  ),
                  if (ref.watch(connectedAccountProvider)?.profile != null)
                    TextButton.icon(
                      onPressed: _loading || _failed || _applied.hasAreaFilters
                          ? null
                          : () async {
                              final saved = await showSavedSearchForm(
                                context,
                                ref,
                                _applied,
                              );
                              if (context.mounted && saved == true) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      context.t('savedSearchRecorded'),
                                    ),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: Text(context.t('savedSearchSave')),
                    ),
                  if (_applied.hasAreaFilters &&
                      ref.watch(connectedAccountProvider)?.profile != null)
                    Text(context.t('mapSavedSearchHelp')),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<bool>(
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
                onSelectionChanged: (selection) =>
                    setState(() => _showMap = selection.single),
              ),
            ),
            if (_showMap) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 320,
                child: ListingAreaMap(
                  listings: _items,
                  radius: _applied.radius,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.t('mapPinCoverage', {
                  'mapped': pins,
                  'total': _items.length,
                }),
              ),
            ],
            if (!_showMap)
              for (final listing in _items)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.home_work_outlined),
                    title: Text(listing.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.neighborhood == null
                              ? listing.city
                              : '${listing.city} · ${listing.neighborhood}',
                        ),
                        ListingPrices(listing: listing),
                        ListingComparisonChip(listingId: listing.id),
                      ],
                    ),
                    trailing: const DirectionalIcon(Icons.chevron_right),
                    onTap: () => context.push(
                      '/browse/${Uri.encodeComponent(listing.id)}',
                    ),
                  ),
                ),
            if (_loading)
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
        ),
      ),
    );
  }
}

class PublicListingDetailScreen extends ConsumerWidget {
  const PublicListingDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(publicListingProvider(id));
    return Scaffold(
      backgroundColor: AppColors.sand,
      bottomNavigationBar: const ListingComparisonAction(),
      appBar: AppBar(title: Text(context.t('publicListingDetails'))),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: ErrorState(
            message: context.t('publicLoadError'),
            onRetry: () => ref.invalidate(publicListingProvider(id)),
          ),
        ),
        data: (listing) => listing == null
            ? Center(
                child: EmptyState(
                  icon: Icons.home_work_outlined,
                  title: context.t('publicListingUnavailable'),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  PublicListingGallery(listingId: id),
                  InfoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(listing.city),
                        if (listing.neighborhood case final String area)
                          Text(area),
                        const SizedBox(height: 12),
                        ListingPrices(listing: listing),
                        if (listing.description case final String description
                            when description.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(description),
                        ],
                      ],
                    ),
                  ),
                  if (listing.amenities.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final amenity in listing.amenities)
                          Chip(label: Text(context.t('mapAmenity_$amenity'))),
                      ],
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ListingComparisonChip(listingId: id),
                  ),
                  if (ref.watch(connectedAccountProvider)?.profile != null) ...[
                    const SizedBox(height: 16),
                    ConnectedSaveListingButton(listingId: id),
                    ConnectedOfferButton(listing: listing),
                    ConnectedContactButton(listingId: id),
                    ConnectedReportListingButton(propertyId: id),
                  ],
                ],
              ),
      ),
    );
  }
}

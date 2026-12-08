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
import 'listing_prices.dart';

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
  final _city = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  DiscoveryPurpose _purpose = DiscoveryPurpose.all;
  PublicListingQuery _applied = const PublicListingQuery();
  List<PublicListing> _items = [];
  String? _nextCursor;
  bool _loading = true;
  bool _failed = false;
  bool _invalid = false;
  bool _retryFirstPage = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _applied = widget.initialQuery;
    _purpose = _applied.purpose;
    _city.text = _applied.city;
    _min.text = _applied.min;
    _max.text = _applied.max;
    _load(reset: true);
  }

  @override
  void dispose() {
    _city.dispose();
    _min.dispose();
    _max.dispose();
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

  void _apply() {
    final query = PublicListingQuery(
      purpose: _purpose,
      city: _city.text.trim(),
      min: _min.text.trim(),
      max: _max.text.trim(),
    );
    setState(() => _invalid = !query.isValid);
    if (_invalid) return;
    FocusScope.of(context).unfocus();
    _applied = query;
    _load(reset: true);
  }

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
                  _field(_city, 'publicCity'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<DiscoveryPurpose>(
                    initialValue: _purpose,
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
                  if (_invalid)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        context.t('publicInvalidFilters'),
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
                      onPressed: _loading || _failed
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
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final listing in _items)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.home_work_outlined),
                  title: Text(listing.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(listing.city),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';

const _comparisonLimit = 3;

final listingComparisonProvider =
    NotifierProvider<ListingComparisonSelection, List<String>>(
      ListingComparisonSelection.new,
    );

class ListingComparisonSelection extends Notifier<List<String>> {
  @override
  List<String> build() {
    // Clear the shortlist when the signed-in session changes.
    ref.watch(connectedAccountProvider);
    return const [];
  }

  void toggle(String id) {
    if (state.contains(id)) {
      state = state.where((selected) => selected != id).toList(growable: false);
    } else if (state.length < _comparisonLimit) {
      state = [...state, id];
    }
  }
}

class ListingComparisonChip extends ConsumerWidget {
  const ListingComparisonChip({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(listingComparisonProvider);
    final selected = ids.contains(listingId);
    return FilterChip(
      label: Text(context.t('listingCompareSelect')),
      selected: selected,
      onSelected: selected || ids.length < _comparisonLimit
          ? (_) =>
                ref.read(listingComparisonProvider.notifier).toggle(listingId)
          : null,
    );
  }
}

class ListingComparisonAction extends ConsumerWidget {
  const ListingComparisonAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(listingComparisonProvider).length;
    if (count == 0) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: count >= 2 ? () => context.push('/browse/compare') : null,
        icon: const Icon(Icons.compare_arrows),
        label: Text(
          context.t('listingCompareCount', {
            'count': count,
            'limit': _comparisonLimit,
          }),
        ),
      ),
    );
  }
}

class ListingComparisonScreen extends ConsumerWidget {
  const ListingComparisonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(listingComparisonProvider);
    final results = [
      for (final id in ids) ref.watch(publicListingProvider(id)),
    ];
    final listings = [
      for (final result in results)
        result.isLoading ? null : result.asData?.value,
    ];

    String? price(String? amount) => amount == null
        ? null
        : context.t('listingCompareJod', {'amount': ltr(amount)});
    DataRow attribute(String label, String? Function(PublicListing?) field) =>
        DataRow(
          cells: [
            DataCell(Text(context.t(label))),
            for (final listing in listings)
              DataCell(Text(field(listing) ?? '—')),
          ],
        );

    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        title: context.t('listingCompareTitle'),
        actions: [
          if (ids.isNotEmpty)
            IconButton(
              tooltip: context.t('listingCompareRefresh'),
              onPressed: () {
                for (final id in ids) {
                  ref.invalidate(publicListingProvider(id));
                }
              },
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: ids.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.compare_arrows,
                      size: 44,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.t('listingCompareEmpty'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Material(
                      color: Theme.of(context).colorScheme.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 16,
                          horizontalMargin: 14,
                          headingRowHeight: 68,
                          dataRowMinHeight: 50,
                          dataRowMaxHeight: 76,
                          columns: [
                            const DataColumn(label: SizedBox.shrink()),
                            for (final result in results)
                              DataColumn(
                                label: SizedBox(
                                  width: 144,
                                  child: Text(
                                    result.when(
                                      skipLoadingOnRefresh: false,
                                      loading: () =>
                                          context.t('listingCompareLoading'),
                                      error: (_, _) =>
                                          context.t('publicLoadError'),
                                      data: (listing) =>
                                          listing?.title ??
                                          context.t('publicListingUnavailable'),
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                          ],
                          rows: [
                            attribute('publicCity', (listing) => listing?.city),
                            attribute('publicPurpose', (listing) {
                              return switch (listing?.purpose) {
                                PublicListingPurpose.rent => context.t(
                                  'publicRent',
                                ),
                                PublicListingPurpose.sale => context.t(
                                  'publicSale',
                                ),
                                PublicListingPurpose.both => context.t(
                                  'ownerPurposeBoth',
                                ),
                                null => null,
                              };
                            }),
                            attribute(
                              'monthlyRent',
                              (listing) => price(listing?.monthlyRentJod),
                            ),
                            attribute(
                              'ownerSalePrice',
                              (listing) => price(listing?.salePriceJod),
                            ),
                            DataRow(
                              cells: [
                                const DataCell(SizedBox.shrink()),
                                for (final id in ids)
                                  DataCell(
                                    TextButton(
                                      onPressed: () => ref
                                          .read(
                                            listingComparisonProvider.notifier,
                                          )
                                          .toggle(id),
                                      child: Text(
                                        context.t('listingCompareRemove'),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

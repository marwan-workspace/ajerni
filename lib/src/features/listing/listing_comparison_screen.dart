import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart' show ltr;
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
      minimum: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: FilledButton.icon(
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

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('listingCompareTitle')),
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
          ? Center(child: Text(context.t('listingCompareEmpty')))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 14,
                    horizontalMargin: 10,
                    headingRowHeight: 64,
                    dataRowMinHeight: 48,
                    dataRowMaxHeight: 72,
                    columns: [
                      const DataColumn(label: SizedBox.shrink()),
                      for (final result in results)
                        DataColumn(
                          label: SizedBox(
                            width: 134,
                            child: Text(
                              result.when(
                                skipLoadingOnRefresh: false,
                                loading: () =>
                                    context.t('listingCompareLoading'),
                                error: (_, _) => context.t('publicLoadError'),
                                data: (listing) =>
                                    listing?.title ??
                                    context.t('publicListingUnavailable'),
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                    ],
                    rows: [
                      attribute('publicCity', (listing) => listing?.city),
                      attribute('publicPurpose', (listing) {
                        return switch (listing?.purpose) {
                          PublicListingPurpose.rent => context.t('publicRent'),
                          PublicListingPurpose.sale => context.t('publicSale'),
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
                                    .read(listingComparisonProvider.notifier)
                                    .toggle(id),
                                child: Text(context.t('listingCompareRemove')),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

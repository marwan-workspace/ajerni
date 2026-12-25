import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/favorites_provider.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/amenities.dart';
import '../../data/models/listing.dart';

const compareLimit = 3;

/// Two or three saved homes side by side.
class CompareHomesScreen extends ConsumerStatefulWidget {
  const CompareHomesScreen({super.key});

  @override
  ConsumerState<CompareHomesScreen> createState() => _CompareHomesScreenState();
}

class _CompareHomesScreenState extends ConsumerState<CompareHomesScreen> {
  final _picked = <String>[];

  void _toggle(String id) => setState(() {
    if (!_picked.remove(id) && _picked.length < compareLimit) _picked.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final isAr = context.l10n.locale.languageCode == 'ar';
    final savedIds = ref.watch(favoritesProvider);
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('listingCompareTitle')),
      body: SafeArea(
        child: ref
            .watch(listingsProvider)
            .when(
              loading: () => const SingleChildScrollView(
                padding: EdgeInsets.all(AppDimens.screenPadding),
                child: ListingListSkeleton(),
              ),
              error: (_, _) => ErrorState(
                message: context.t('connectedAccountError'),
                onRetry: () => ref.invalidate(listingsProvider),
              ),
              data: (listings) {
                final saved = listings.where((home) => savedIds.contains(home.id)).toList();
                if (saved.length < 2) {
                  return EmptyState(icon: Icons.compare_arrows, title: context.t('compareNeedTwo'));
                }
                final homes = [
                  for (final id in _picked) ...saved.where((home) => home.id == id),
                ];
                return ListView(
                  padding: const EdgeInsets.all(AppDimens.screenPadding),
                  children: [
                    Text(context.t('compareChoose', {'n': compareLimit}), style: context.type.small),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final home in saved)
                          PillChip(
                            label: home.title(isAr),
                            selected: _picked.contains(home.id),
                            onTap: _picked.contains(home.id) || _picked.length < compareLimit
                                ? () => _toggle(home.id)
                                : null,
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (homes.length >= 2) _Comparison(homes: homes, isAr: isAr),
                  ],
                );
              },
            ),
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  final List<Listing> homes;
  final bool isAr;
  const _Comparison({required this.homes, required this.isAr});

  @override
  Widget build(BuildContext context) {
    final cheapest = homes.map((home) => home.priceJod).reduce((a, b) => a < b ? a : b);
    String count(int value) => value > 0 ? '$value' : '—';
    final rows = <(String, String Function(Listing))>[
      (homes.every((home) => home.forSale) ? 'marketsale' : 'monthlyRent', (home) => formatJod(context, home.priceText)),
      ('areaFilter', (home) => home.locationLineFor(isAr)),
      ('compareBedrooms', (home) => count(home.beds)),
      ('compareBathrooms', (home) => count(home.baths)),
      ('sizeFilter', (home) => count(home.areaSqm)),
      (
        'propertyTypeFilter',
        (home) => (isAr ? propertyTypeLabelsAr : propertyTypeLabelsEn)[home.propertyType] ?? '—',
      ),
      (
        'amenitiesFilter',
        (home) => home.amenityKeys.isEmpty
            ? '—'
            : home.amenityKeys.map((key) => (isAr ? amenityLabelsAr : amenityLabelsEn)[key] ?? key).join('\n'),
      ),
    ];
    Widget columns(List<Widget> cells) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, cell) in cells.indexed) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(child: cell),
        ],
      ],
    );
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          columns([
            for (final home in homes)
              InkWell(
                onTap: () => openListing(context, home.id),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: ListingImagePlaceholder(
                        variant: home.archVariant,
                        height: 86,
                        photoAsset: home.photoAsset,
                        photoUrl: home.photoUrl,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(home.title(isAr), maxLines: 3, overflow: TextOverflow.ellipsis, style: context.type.cardTitleMedium),
                  ],
                ),
              ),
          ]),
          for (final (label, value) in rows) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1)),
            Text(context.t(label), style: context.type.small),
            const SizedBox(height: 4),
            columns([
              for (final home in homes)
                Text(
                  value(home),
                  style: context.type.body.copyWith(
                    fontWeight: label == 'monthlyRent' && home.priceJod == cheapest ? FontWeight.w700 : null,
                    color: label == 'monthlyRent' && home.priceJod == cheapest ? AppColors.badgeGreenText : null,
                  ),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

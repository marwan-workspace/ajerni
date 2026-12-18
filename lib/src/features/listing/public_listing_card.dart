import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ajerni_primitives.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'connected_listing_gallery.dart';
import 'listing_comparison_screen.dart';
import 'listing_prices.dart';

const _maxVisibleFacts = 3;

class PublicListingCard extends StatelessWidget {
  const PublicListingCard({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final locale = Localizations.localeOf(context);
    final title = splitBilingualTitle(listing.title, locale).primary;
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    void open() => context.push('/browse/${Uri.encodeComponent(listing.id)}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: surfaces.card,
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: surfaces.borderSubtle),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: open,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListingCardCover(listing: listing),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DefaultTextStyle(
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                          child: ListingPrices(listing: listing),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        if (location.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (listing.amenities.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ListingFacts(amenities: listing.amenities),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ListingComparisonChip(listingId: listing.id),
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('detailsTitle'),
                    onPressed: open,
                    icon: Icon(Icons.arrow_forward, color: colors.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cropped cover photo, or a calm Amman-stone district tile when no cover exists.
class ListingCardCover extends StatelessWidget {
  const ListingCardCover({super.key, required this.listing});
  final PublicListing listing;

  String _purposeLabel(BuildContext context) => switch (listing.purpose) {
    PublicListingPurpose.rent => context.t('publicRent'),
    PublicListingPurpose.sale => context.t('publicSale'),
    PublicListingPurpose.both =>
      '${context.t('publicRent')} · ${context.t('publicSale')}',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final photoId = listing.coverPhotoId;
    final purposeLabel = _purposeLabel(context);
    if (photoId != null) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ListingCover(listingId: listing.id, photoId: photoId),
            PositionedDirectional(
              top: 10,
              start: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Text(
                    purposeLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final neighborhood = listing.neighborhood;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [surfaces.coverStart, surfaces.coverEnd],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: surfaces.card.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: surfaces.borderSubtle),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    Icons.apartment_outlined,
                    size: 20,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      neighborhood ?? purposeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    if (neighborhood != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        purposeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (listing.hasPublicPin) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: AreaBadge(label: context.t('marketplaceArea')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Amenity facts from the public listing, capped so cards keep an even rhythm.
class ListingFacts extends StatelessWidget {
  const ListingFacts({super.key, required this.amenities});
  final List<String> amenities;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final surfaces = context.surfaces;
    final shown = amenities.take(_maxVisibleFacts).toList();
    final extra = amenities.length - shown.length;
    Widget fact(String label) => DecoratedBox(
      decoration: BoxDecoration(
        color: surfaces.raised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final item in shown) fact(context.t('mapAmenity_$item')),
        if (extra > 0) fact('+$extra'),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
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
    final location = [listing.neighborhood, listing.city].nonNulls.join(' · ');
    void open() => context.push('/browse/${Uri.encodeComponent(listing.id)}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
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
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (location.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 18,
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
                        const SizedBox(height: 10),
                        DefaultTextStyle(
                          style: theme.textTheme.titleMedium!.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                          child: ListingPrices(listing: listing),
                        ),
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
              padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 8),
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
                    icon: Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.arrow_back
                          : Icons.arrow_forward,
                      color: colors.primary,
                    ),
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

/// Cropped cover photo, or a branded placeholder when no cover exists.
class ListingCardCover extends StatelessWidget {
  const ListingCardCover({super.key, required this.listing});
  final PublicListing listing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final photoId = listing.coverPhotoId;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: photoId != null
          ? ListingCover(listingId: listing.id, photoId: photoId)
          : ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.primaryContainer,
                      colors.surfaceContainerHigh,
                    ],
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.apartment_outlined,
                    size: 48,
                    color: colors.onPrimaryContainer.withValues(alpha: 0.7),
                  ),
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
    final shown = amenities.take(_maxVisibleFacts).toList();
    final extra = amenities.length - shown.length;
    Widget fact(String label) => DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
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

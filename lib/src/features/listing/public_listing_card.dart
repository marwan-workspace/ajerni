import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/public_listings_repository.dart';
import 'connected_listing_gallery.dart';
import 'listing_comparison_screen.dart';
import 'listing_prices.dart';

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
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: open,
              child: listing.coverPhotoId != null
                  ? AspectRatio(
                      aspectRatio: 1.7,
                      child: ListingCover(
                        listingId: listing.id,
                        photoId: listing.coverPhotoId!,
                      ),
                    )
                  : ColoredBox(
                      color: colors.surfaceContainerLow,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              color: colors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                location,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.apartment_outlined,
                              size: 32,
                              color: colors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              title: Text(
                listing.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (listing.coverPhotoId != null) Text(location),
                  const SizedBox(height: 6),
                  DefaultTextStyle(
                    style: theme.textTheme.titleMedium!.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    child: ListingPrices(listing: listing),
                  ),
                  if (listing.amenities.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        listing.amenities
                            .map((item) => context.t('mapAmenity_$item'))
                            .join(' · '),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ListingComparisonChip(listingId: listing.id),
                        ),
                      ),
                      Icon(Icons.arrow_forward, color: colors.primary),
                    ],
                  ),
                ],
              ),
              onTap: open,
            ),
          ],
        ),
      ),
    );
  }
}

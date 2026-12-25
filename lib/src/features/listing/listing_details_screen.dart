import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../data/repositories/connected_messaging.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/favorite_button.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../core/widgets/members_only.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../data/amenities.dart';
import '../../data/models/listing.dart';
import '../moderation/report_dialog.dart';

const _amenityIcons = amenityIcons;
const _amenityLabelsEn = amenityLabelsEn;
const _amenityLabelsAr = amenityLabelsAr;

/// Opens (or resumes) the real conversation with this listing's owner; in
/// mock mode there is no backend to talk to, so it just explains that.
Future<void> _messageOwner(BuildContext context, WidgetRef ref, String listingId, {bool viewing = false}) async {
  final auth = ref.read(authControllerProvider.notifier);
  if (!auth.isConnected) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('messagingPlaceholder'))));
    return;
  }
  if (askGuestToLogIn(context, ref)) return;
  try {
    final conversation = await auth.authenticated((account) => MessagingRepository(account).open(listingId));
    if (!context.mounted) return;
    context.push('/conversation/${conversation.id}');
    if (viewing) context.push('/conversation/${conversation.id}/viewings');
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('conversationOpenFailed'))));
  }
}

class ListingDetailsScreen extends ConsumerWidget {
  final String listingId;
  const ListingDetailsScreen({super.key, required this.listingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final listingAsync = ref.watch(listingByIdProvider(listingId));

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: listingAsync.when(
        loading: () => const ListingDetailsSkeleton(),
        error: (e, _) => SafeArea(
          child: ErrorState(onRetry: () => ref.invalidate(listingByIdProvider(listingId))),
        ),
        data: (listing) {
          if (listing == null) {
            return SafeArea(
              child: EmptyState(
                icon: Icons.home_work_outlined,
                title: context.t('listingUnavailable'),
                body: context.t('listingUnavailableBody'),
                action: SecondaryButton(
                  label: context.t('goHome'),
                  expand: false,
                  onPressed: () => context.go('/home'),
                ),
              ),
            );
          }
          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _ImageHeader(listing: listing)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 140),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t(listing.forSale ? 'forSaleHeading' : 'forRent'), style: context.type.chip.copyWith(color: AppColors.rustText)),
                          const SizedBox(height: 6),
                          Text(listing.title(isAr), style: context.type.hero.copyWith(color: AppColors.textMain)),
                          const SizedBox(height: 4),
                          Text(listing.locationLineFor(isAr), style: context.type.body.copyWith(color: AppColors.rustText)),
                          const SizedBox(height: 8),
                          if (listing.rating > 0) ...[
                            Row(
                              children: [
                                const Icon(Icons.star_rounded, color: AppColors.star, size: 18),
                                const SizedBox(width: 4),
                                Text(
                                  listing.reviewCount > 0
                                      ? context.t('ratingReviews', {'rating': listing.rating.toStringAsFixed(1), 'count': listing.reviewCount})
                                      : listing.rating.toStringAsFixed(1),
                                  style: context.type.body.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                          RichText(
                            textScaler: MediaQuery.textScalerOf(context),
                            text: TextSpan(
                              children: [
                                TextSpan(text: '${listing.priceText} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceLarge),
                                TextSpan(text: listing.forSale ? '' : context.t('perMonth'), style: context.type.small),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              AppBadge.ownerNoCommission(context.t('ownerNoCommission')),
                              if (!listing.forSale) AppBadge.digitalContract(context.t('digitalContract')),
                            ],
                          ),
                          const SizedBox(height: 18),
                          if (listing.beds > 0 || listing.baths > 0 || listing.areaSqm > 0)
                            InfoCard(
                              child: Wrap(
                                alignment: WrapAlignment.spaceAround,
                                spacing: 16,
                                runSpacing: 8,
                                children: [
                                  if (listing.beds > 0) SpecChip(icon: Icons.bed_outlined, label: context.t(listing.beds == 1 ? 'bedOne' : 'bedsCount', {'n': listing.beds})),
                                  if (listing.baths > 0) SpecChip(icon: Icons.bathtub_outlined, label: context.t(listing.baths == 1 ? 'bathOne' : 'bathsCount', {'n': listing.baths})),
                                  if (listing.areaSqm > 0) SpecChip(icon: Icons.square_foot_outlined, label: context.t('areaUnit', {'n': listing.areaSqm})),
                                ],
                              ),
                            ),
                          const SizedBox(height: 22),
                          Text(context.t('aboutThisHome'), style: context.type.sectionHeading),
                          const SizedBox(height: 8),
                          Text(listing.description(isAr), style: context.type.body),
                          const SizedBox(height: 22),
                          if (listing.amenityKeys.isNotEmpty) ...[
                            Text(context.t('amenities'), style: context.type.sectionHeading),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: listing.amenityKeys.map((key) {
                                final label = isAr ? _amenityLabelsAr[key] ?? key : _amenityLabelsEn[key] ?? key;
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppColors.card,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(_amenityIcons[key] ?? Icons.check, size: 16, color: AppColors.textBody),
                                      const SizedBox(width: 6),
                                      Text(label, style: context.type.small.copyWith(color: AppColors.textBody)),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 22),
                          ],
                          // Lease terms and rent offers apply to rentals only.
                          if (!listing.forSale && listing.statesLeaseTerms) ...[
                            Text(context.t('leaseTerms'), style: context.type.sectionHeading),
                            const SizedBox(height: 10),
                            InfoCard(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                children: [
                                  KeyValueRow(label: context.t('leaseDuration'), value: context.count('months', listing.leaseDurationMonths)),
                                  KeyValueRow(label: context.t('paymentSchedule'), value: context.t(listing.paymentScheduleKey)),
                                  KeyValueRow(
                                    label: context.t('utilities'),
                                    value: listing.utilitiesKey == 'tenant' ? context.t('paidByTenant') : context.t('propertyOwner'),
                                    showDivider: false,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                          Text(context.t('meetOwner'), style: context.type.sectionHeading),
                          const SizedBox(height: 10),
                          InfoCard(
                            child: Row(
                              children: [
                                AvatarInitials(initials: listing.ownerInitials),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(listing.ownerName, style: context.type.cardTitleMedium),
                                      Text(context.t('propertyOwner'), style: context.type.small.copyWith(color: AppColors.rustText)),
                                    ],
                                  ),
                                ),
                                if (listing.ownerVerified) AppBadge.ownerNoCommission(context.t('verified')),
                              ],
                            ),
                          ),
                          if (ref.read(authControllerProvider.notifier).isConnected) ...[
                            const SizedBox(height: 10),
                            LinkCard(
                              icon: Icons.event_outlined,
                              title: context.t('viewingRequest'),
                              subtitle: context.t('viewingRequestHint'),
                              onTap: () => _messageOwner(context, ref, listing.id, viewing: true),
                            ),
                            Center(
                              child: TextLinkButton(
                                label: context.t('listingReportAction'),
                                color: AppColors.textMuted,
                                onPressed: () {
                                  if (!askGuestToLogIn(context, ref)) reportListing(context, listing.id);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: StickyActionBar(
                  child: Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: context.t('messageOwner'),
                          onPressed: () => _messageOwner(context, ref, listing.id),
                        ),
                      ),
                      if (!listing.forSale) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: PrimaryButton(
                            label: context.t('makeOfferButton'),
                            onPressed: () => context.push('/make-offer/${listing.id}'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ImageHeader extends ConsumerStatefulWidget {
  final Listing listing;
  const _ImageHeader({required this.listing});

  @override
  ConsumerState<_ImageHeader> createState() => _ImageHeaderState();
}

class _ImageHeaderState extends ConsumerState<_ImageHeader> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final galleryUrls = ref.watch(listingPhotoUrlsProvider(listing.id)).value ?? const <String>[];
    final photoUrls = galleryUrls.isNotEmpty
        ? galleryUrls
        : [if (listing.photoUrl != null && listing.photoUrl!.isNotEmpty) listing.photoUrl!];
    final pageIndex = _page.clamp(0, photoUrls.isEmpty ? 0 : photoUrls.length - 1);
    final counterLabel = photoUrls.length > 1
        ? '${pageIndex + 1} / ${photoUrls.length}'
        : null;

    return Column(
      children: [
        Container(
          color: AppColors.card,
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  child: GlassCircle(
                    size: AppDimens.iconButtonSize,
                    tint: AppColors.surfaceMuted,
                    tintOpacity: 1,
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Icon(Icons.arrow_back, color: AppColors.textMain),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(context.t('detailsTitle'), style: context.type.cardTitleMedium.copyWith(color: AppColors.textMain, fontSize: 18))),
              ],
            ),
          ),
        ),
        Stack(
          children: [
            if (photoUrls.length > 1)
              SizedBox(
                height: 260,
                width: double.infinity,
                child: PageView.builder(
                  itemCount: photoUrls.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) => ListingImagePlaceholder(
                    variant: listing.archVariant,
                    height: 260,
                    photoAsset: listing.photoAsset,
                    photoUrl: photoUrls[index],
                  ),
                ),
              )
            else
              ListingImagePlaceholder(
                variant: listing.archVariant,
                height: 260,
                photoAsset: listing.photoAsset,
                photoUrl: photoUrls.isNotEmpty ? photoUrls.first : listing.photoUrl,
              ),
            PositionedDirectional(
              top: 14,
              start: 14,
              child: listing.verifiedTitle
                  ? AppBadge.verifiedTitle(context.t('verifiedTitle'))
                  : AppBadge.basicListing(context.t('basicListing')),
            ),
            PositionedDirectional(
              top: 14,
              end: 14,
              child: FavoriteButton(listingId: listing.id),
            ),
            if (counterLabel != null)
              PositionedDirectional(
                bottom: 14,
                end: 14,
                child: GlassSurface(
                  radius: 999,
                  tint: Colors.black,
                  tintOpacity: 0.35,
                  blurSigma: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  showRim: false,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(counterLabel, style: context.type.chip.copyWith(color: Colors.white, fontSize: 12)),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

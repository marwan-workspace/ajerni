import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../data/models/app_user.dart';
import '../../data/models/deal.dart';

class RentalsScreen extends ConsumerStatefulWidget {
  const RentalsScreen({super.key});

  @override
  ConsumerState<RentalsScreen> createState() => _RentalsScreenState();
}

class _RentalsScreenState extends ConsumerState<RentalsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final user = ref.watch(authControllerProvider);
    final isOwner = user.role == UserRole.owner;
    // In this single-mock-deal MVP there is only ever one deal in flight;
    // an owner should still only see it here when it is on one of their
    // own listings, not on some other owner's property.
    final rawDeal = ref.watch(dealControllerProvider);
    final deal = (isOwner && rawDeal != null && rawDeal.listing.ownerId != user.id) ? null : rawDeal;
    final isSigned = deal != null && deal.stage == DealStage.signed;
    final isPending = deal != null && !isSigned && deal.stage != DealStage.none;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Column(
        children: [
          Container(
            color: AppColors.card,
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 12, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                  child: Text(context.t('myRentalsTitle'), style: context.type.body.copyWith(color: AppColors.rustText, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                  child: Text(context.t('yourRentalJourney'), style: context.type.hero),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                  child: SegmentedToggle(
                    labels: [context.t('active'), context.t('offersTab'), context.t('past')],
                    selectedIndex: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
          Expanded(
            child: _buildTabContent(context, isAr, isOwner, deal, isSigned, isPending),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(BuildContext context, bool isAr, bool isOwner, Deal? deal, bool isSigned, bool isPending) {
    if (_tab == 0) {
      if (!isSigned || deal == null) {
        return EmptyState(icon: Icons.key_outlined, title: context.t('noActiveRentals'));
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 140),
        children: [
          InkWell(
            onTap: () => context.push('/signed'),
            borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
            child: GlassSurface(
              radius: AppDimens.cardRadiusLarge,
              tint: AppColors.card,
              tintOpacity: 0.6,
              blurSigma: 16,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ListingImagePlaceholder(
                        variant: deal.listing.archVariant,
                        height: 140,
                        photoAsset: deal.listing.photoAsset,
                        photoUrl: deal.listing.photoUrl,
                      ),
                      PositionedDirectional(
                        top: 12,
                        start: 12,
                        child: AppBadge(label: context.t('contractSigned'), background: AppColors.green, foreground: Colors.white),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(deal.listing.title(isAr), style: context.type.cardTitle),
                        Text(deal.listing.locationLineFor(isAr), style: context.type.small.copyWith(color: AppColors.rustText)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _StatTile(
                                label: context.t('startsLabel'),
                                value: ltr('${deal.leaseStart.day}/${deal.leaseStart.month}/${deal.leaseStart.year}'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _StatTile(
                                label: context.t('firstRent'),
                                value: '${deal.agreedRent} ${isAr ? 'دينار' : 'JOD'}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: SecondaryButton(label: context.t('viewContract'), onPressed: () => context.push('/signed'))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PrimaryButton(
                                label: context.t('moveInPhotosButton'),
                                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(context.t('moveInPhotosPlaceholder'))),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    if (_tab == 1) {
      if (!isPending || deal == null) {
        return EmptyState(icon: Icons.local_offer_outlined, title: context.t('noOffers'));
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 140),
        children: [
          InkWell(
            onTap: () {
              if (isOwner) {
                context.push('/owner-offer');
              } else if (deal.stage == DealStage.counterReceived) {
                context.push('/counter-offer');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.t('ownerCanRespondNote'))),
                );
              }
            },
            child: InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(deal.listing.title(isAr), style: context.type.cardTitle)),
                      AppBadge(label: context.t('offerSent'), background: AppColors.badgeAmberBg, foreground: AppColors.badgeAmberText),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(context.t('yourOfferWaiting', {'amount': deal.offerAmount}), style: context.type.small),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return EmptyState(icon: Icons.history, title: context.t('noPastRentals'));
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.segmentBg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.type.small),
          Text(value, style: context.type.cardTitleMedium),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/listing_image_placeholder.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/rental_offers_repository.dart';
import '../contract/contract_screen.dart' show contractTone;
import '../offer/offer_screen.dart' show offerTone;

/// The Active, Offers and Past lists of the Rentals tab with real records.
class ConnectedRentals extends ConsumerWidget {
  final int tab;
  const ConnectedRentals({super.key, required this.tab});

  static bool _past(RentalContract contract) =>
      contract.status == ContractStatus.completed || contract.status == ContractStatus.terminated;

  static bool _closed(RentalOffer offer) =>
      offer.status == RentalOfferStatus.rejected || offer.status == RentalOfferStatus.cancelled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = tab == 0 ? null : ref.watch(rentalOffersProvider);
    final contracts = tab == 1 ? null : ref.watch(rentalContractsProvider);
    Future<void> refresh() async {
      ref.invalidate(rentalOffersProvider);
      ref.invalidate(rentalContractsProvider);
      try {
        await Future.wait([
          if (tab != 0) ref.read(rentalOffersProvider.future),
          if (tab != 1) ref.read(rentalContractsProvider.future),
        ]);
      } catch (_) {
        // The list below shows the failure.
      }
    }

    if ((offers?.hasError ?? false) || (contracts?.hasError ?? false)) {
      return ErrorState(message: context.t('rentalsLoadFailed'), onRetry: refresh);
    }
    if ((offers != null && !offers.hasValue) || (contracts != null && !contracts.hasValue)) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(AppDimens.screenPadding),
        child: ListingListSkeleton(),
      );
    }
    final cards = <Widget>[
      if (contracts != null)
        for (final contract in contracts.requireValue)
          if (_past(contract) == (tab == 2)) _ContractCard(contract: contract),
      if (offers != null)
        for (final offer in offers.requireValue)
          if (_closed(offer) == (tab == 2)) _OfferCard(offer: offer),
    ];
    final (icon, title) = switch (tab) {
      0 => (Icons.key_outlined, 'noActiveRentals'),
      1 => (Icons.local_offer_outlined, 'noOffers'),
      _ => (Icons.history, 'noPastRentals'),
    };
    return RefreshIndicator(
      onRefresh: refresh,
      color: AppColors.green,
      backgroundColor: AppColors.card,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 18, AppDimens.screenPadding, 140),
        children: cards.isEmpty ? [EmptyState(icon: icon, title: context.t(title))] : cards,
      ),
    );
  }
}

class _ContractCard extends ConsumerWidget {
  final RentalContract contract;
  const _ContractCard({required this.contract});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = context.l10n.locale.languageCode == 'ar';
    final home = ref.watch(journeyHomeProvider(contract.propertyId)).valueOrNull;
    final active = contract.status == ContractStatus.active;
    void open() => context.push('/contracts/${contract.id}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
        child: GlassSurface(
          radius: AppDimens.cardRadiusLarge,
          tint: AppColors.card,
          tintOpacity: 0.6,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ListingImagePlaceholder(
                    variant: home?.archVariant ?? 0,
                    height: 140,
                    // The same pictures the listing itself shows.
                    photoUrl: home?.photoUrl,
                    photoAsset: home?.photoAsset,
                  ),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: StatusBadge(
                      context.t('contractStatus_${contract.status.wireName}'),
                      tone: contractTone(contract.status),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(home?.title(isAr) ?? context.t('journeyHomeFallback'), style: context.type.cardTitle),
                    if (home != null)
                      Text(home.locationLineFor(isAr), style: context.type.small.copyWith(color: AppColors.rustText)),
                    if (home != null && home.beds > 0)
                      Text(
                        [
                          "${context.t('homeBeds')}: ${ltr('${home.beds}')}",
                          if (home.baths > 0) "${context.t('homeBaths')}: ${ltr('${home.baths}')}",
                          if (home.areaSqm > 0) "${ltr('${home.areaSqm}')} ${context.t('unitSqm')}",
                        ].join(' · '),
                        style: context.type.small,
                      ),
                    const SizedBox(height: 12),
                    // Both boxes take the height of the taller one.
                    IntrinsicHeight(child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: StatTile(
                            label: context.t('startsLabel'),
                            value: formatDay(context, contract.startsOn),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: StatTile(
                            label: context.t('monthlyRent'),
                            value: contract.monthlyRent == null ? '—' : formatJod(context, contract.monthlyRent!),
                          ),
                        ),
                      ],
                    )),
                    const SizedBox(height: 12),
                    if (active)
                      Row(
                        children: [
                          Expanded(
                            child: SecondaryButton(label: context.t('viewContract'), onPressed: open),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PrimaryButton(
                              label: context.t('tenancy_rent'),
                              onPressed: () => context.push('/contracts/${contract.id}/tenancy/rent'),
                            ),
                          ),
                        ],
                      )
                    else
                      SecondaryButton(
                        label: context.t(
                          contract.status == ContractStatus.draft ? 'reviewContractTitle' : 'viewContract',
                        ),
                        onPressed: open,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfferCard extends ConsumerWidget {
  final RentalOffer offer;
  const _OfferCard({required this.offer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = context.l10n.locale.languageCode == 'ar';
    final home = ref.watch(journeyHomeProvider(offer.propertyId)).valueOrNull;
    final received = offer.lessorId == ref.watch(authControllerProvider.select((user) => user.id));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => context.push('/offers/${offer.id}'),
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        child: InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(home?.title(isAr) ?? context.t('journeyHomeFallback'), style: context.type.cardTitle),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(context.t('offer_${offer.status.name}'), tone: offerTone(offer.status)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [
                  context.t(received ? 'offerReceivedLabel' : 'offerSentLabel'),
                  if (home != null) home.locationLineFor(isAr),
                ].join(' · '),
                style: context.type.small,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

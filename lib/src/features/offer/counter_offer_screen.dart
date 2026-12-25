import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/badges.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/sticky_action_bar.dart';

class CounterOfferScreen extends ConsumerWidget {
  const CounterOfferScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final deal = ref.watch(dealControllerProvider);

    if (deal == null || deal.counterAmount == null) {
      return Scaffold(body: Center(child: Text(context.t('noOffers'))));
    }
    final listing = deal.listing;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 160),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JourneyHeader(
                  title: context.t('offerDetailsTitle'),
                  eyebrow: context.t('negotiationStep'),
                  heroTitle: context.t('ownerRepliedTitle'),
                  subtitle: context.t('counterSubtitle'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(listing.title(isAr), style: context.type.cardTitle),
                                  Text(listing.locationLineFor(isAr), style: context.type.small.copyWith(color: AppColors.rustText)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppBadge(label: context.t('counterOfferReceived'), background: AppColors.rust, foreground: Colors.white),
                      const SizedBox(height: 14),
                      Row(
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
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('ownersProposedTerms'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RichText(
                                    textScaler: MediaQuery.textScalerOf(context),
                                    text: TextSpan(
                                      children: [
                                        TextSpan(text: '${deal.counterAmount} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceLarge),
                                        TextSpan(text: context.t('perMonth'), style: context.type.small),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.t('yourPreviousOffer', {'n': deal.offerAmount}),
                                    style: context.type.small.copyWith(color: AppColors.rustText),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            KeyValueRow(label: context.t('leaseDuration'), value: context.count('months', deal.leaseDurationMonths)),
                            KeyValueRow(
                              label: context.t('moveInDate'),
                              value: '${deal.moveInDate.day}/${deal.moveInDate.month}/${deal.moveInDate.year}',
                              ltrValue: true,
                            ),
                            KeyValueRow(label: context.t('paymentSchedule'), value: context.t('monthly'), showDivider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(context.t('acceptingLocksNote'), style: context.type.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const StatusBarCover(),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: StickyActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextLinkButton(
                    label: context.t('declineCounterOffer'),
                    onPressed: () {
                      ref.read(dealControllerProvider.notifier).tenantDeclines();
                      context.go('/home');
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: context.t('sendCounterOffer'),
                          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.t('counterOfferPlaceholder'))),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: context.t('acceptTerms'),
                          onPressed: () {
                            ref.read(dealControllerProvider.notifier).tenantAcceptsCounter();
                            context.push('/verify');
                          },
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
    );
  }
}

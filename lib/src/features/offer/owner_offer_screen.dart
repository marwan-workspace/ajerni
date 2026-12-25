import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/sticky_action_bar.dart';

class OwnerOfferScreen extends ConsumerWidget {
  const OwnerOfferScreen({super.key});

  Future<void> _counter(BuildContext context, WidgetRef ref, num suggested) async {
    final controller = TextEditingController(text: suggested.toString());
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.t('counterOfferButton')),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.payments_outlined),
            suffixText: dialogContext.l10n.locale.languageCode == 'ar' ? 'دينار' : 'JOD',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.t('cancel'))),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, int.tryParse(controller.text) ?? suggested),
            child: Text(dialogContext.t('sendCounterOffer')),
          ),
        ],
      ),
    );
    if (amount != null) {
      ref.read(dealControllerProvider.notifier).ownerSendsCounter(amount);
      if (context.mounted) context.push('/counter-offer');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final deal = ref.watch(dealControllerProvider);

    if (deal == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: EmptyState(icon: Icons.local_offer_outlined, title: context.t('noOffers'))),
      );
    }

    final listing = deal.listing;
    final delta = deal.offerAmount - listing.priceJod;
    final belowListed = delta < 0;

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
                  title: context.t('newOfferTitle'),
                  eyebrow: context.t('ownerOfferReceived'),
                  heroTitle: context.t('someoneWantsHome'),
                  subtitle: context.t('replyNote'),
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
                            const Divider(height: 1),
                            KeyValueRow(
                              label: context.t('listedRent'),
                              value: '${listing.priceJod} ${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')}',
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      InfoCard(
                        child: Row(
                          children: [
                            AvatarInitials(initials: deal.tenantInitials),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(deal.tenantName, style: context.type.cardTitleMedium),
                                  Text(context.t('prospectiveTenant'), style: context.type.small.copyWith(color: AppColors.rustText)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.shield_outlined, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Expanded(child: Text(context.t('identityCheckNote'), style: context.type.small)),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('theOffer'), style: context.type.sectionHeading),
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
                                        TextSpan(text: '${deal.offerAmount} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceLarge),
                                        TextSpan(text: context.t('perMonth'), style: context.type.small),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.t(belowListed ? 'belowListedRent' : 'aboveListedRent', {'n': delta.abs()}),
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
                      if (deal.message.trim().isNotEmpty) ...[
                        const SizedBox(height: 18),
                        InfoCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.t('messageFrom', {'name': deal.tenantName.split(' ').first}), style: context.type.small),
                              const SizedBox(height: 6),
                              Text(deal.message, style: context.type.body),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lock_outline, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Expanded(child: Text(context.t('offersBelowFloorNote'), style: context.type.small)),
                        ],
                      ),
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
                    label: context.t('declineOffer'),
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
                          label: context.t('counterOfferButton'),
                          onPressed: () => _counter(context, ref, deal.offerAmount + 10),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          label: context.t('acceptOffer'),
                          onPressed: () {
                            ref.read(dealControllerProvider.notifier).ownerAcceptsOriginalOffer();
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

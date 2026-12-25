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
import '../../data/models/deal.dart';

class VerifyIdentityScreen extends ConsumerWidget {
  const VerifyIdentityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final deal = ref.watch(dealControllerProvider);
    if (deal == null) {
      return Scaffold(body: Center(child: Text(context.t('noOffers'))));
    }
    final listing = deal.listing;
    final verifying = deal.tenantVerification == VerificationStatus.inProgress;
    final verified = deal.tenantVerification == VerificationStatus.verified;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JourneyHeader(
                  title: context.t('verifyIdentityTitle'),
                  eyebrow: context.t('stepOf', {'a': 1, 'b': 4}),
                  heroTitle: context.t('termsAgreedTitle'),
                  subtitle: context.t('verifySubtitle'),
                  totalSteps: 4,
                  currentStep: 1,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.t('agreedTerms'), style: context.type.cardTitleMedium),
                                  const SizedBox(height: 10),
                                  RichText(
                                    textScaler: MediaQuery.textScalerOf(context),
                                    text: TextSpan(
                                      children: [
                                        TextSpan(text: '${deal.agreedRent} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceMedium),
                                        TextSpan(text: context.t('perMonth'), style: context.type.small),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${context.count('months', deal.leaseDurationMonths)} · ${context.t('startsOn', {'date': ltr('${deal.leaseStart.day}/${deal.leaseStart.month}/${deal.leaseStart.year}')})}',
                                    style: context.type.small,
                                  ),
                                ],
                              ),
                            ),
                            AppBadge(
                              label: context.t('locked'),
                              background: AppColors.badgeGreenBg,
                              foreground: AppColors.badgeGreenText,
                              icon: Icons.lock_outline,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('whoHasVerified'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  AvatarInitials(initials: listing.ownerInitials),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(listing.ownerName, style: context.type.cardTitleMedium),
                                        Text(context.t('landlord'), style: context.type.small),
                                      ],
                                    ),
                                  ),
                                  AppBadge(label: context.t('verified'), background: AppColors.badgeGreenBg, foreground: AppColors.badgeGreenText),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  AvatarInitials(initials: deal.tenantInitials, background: AppColors.segmentBg, foreground: AppColors.textMain),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(context.t('you'), style: context.type.cardTitleMedium),
                                        Text(context.t('tenant'), style: context.type.small),
                                      ],
                                    ),
                                  ),
                                  AppBadge(
                                    label: verified ? context.t('verified') : (verifying ? context.t('verifying') : context.t('notStarted')),
                                    background: verified ? AppColors.badgeGreenBg : AppColors.badgeAmberBg,
                                    foreground: verified ? AppColors.badgeGreenText : AppColors.badgeAmberText,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('threeQuickSteps'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _StepRow(number: 1, title: context.t('stepIdPhoto'), desc: context.t('stepIdPhotoDesc')),
                            const Divider(height: 1),
                            _StepRow(number: 2, title: context.t('stepSelfie'), desc: context.t('stepSelfieDesc')),
                            const Divider(height: 1),
                            _StepRow(
                              number: 3,
                              title: context.t('stepConfirmPhone'),
                              desc: context.t('stepConfirmPhoneDesc', {'phone': ltr('+962 7•• ••• 482')}),
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.shield_outlined, size: 18, color: AppColors.textMuted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.t('dataProtectionNote'), style: context.type.small),
                                TextLinkButton(
                                  label: context.t('howWeProtectData'),
                                  onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: Text(context.t('howWeProtectData')),
                                      content: Text(context.t('dataProtectionDetail')),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.of(dialogContext).pop(),
                                          child: Text(context.t('ok')),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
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
          const StatusBarCover(),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: StickyActionBar(
              child: PrimaryButton(
                label: verifying ? context.t('verifying') : context.t('startVerification'),
                onPressed: verifying
                    ? null
                    : () async {
                        if (verified) {
                          context.push('/review');
                          return;
                        }
                        await ref.read(dealControllerProvider.notifier).startTenantVerification();
                        if (context.mounted) context.push('/review');
                      },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int number;
  final String title;
  final String desc;
  final bool showDivider;
  const _StepRow({required this.number, required this.title, required this.desc, this.showDivider = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 14, backgroundColor: AppColors.green, child: Text('$number', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.cardTitleMedium),
                Text(desc, style: context.type.small),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../core/services/contract_pdf_service.dart';
import '../../data/models/deal.dart';

class SignedContractScreen extends ConsumerWidget {
  const SignedContractScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final deal = ref.watch(dealControllerProvider);
    if (deal == null || deal.contractHash == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: EmptyState(icon: Icons.description_outlined, title: context.t('noOffers'))),
      );
    }
    final listing = deal.listing;
    final shortHash = '${deal.contractHash!.substring(0, 4)} ${deal.contractHash!.substring(4, 8)} ${deal.contractHash!.substring(8, 12)} … ${deal.contractHash!.substring(deal.contractHash!.length - 4)}';

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 150),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  color: AppColors.card,
                  padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Text(context.t('contractSignedTitle'), style: context.type.cardTitleMedium.copyWith(color: AppColors.textMain, fontSize: 18))),
                            Semantics(
                              button: true,
                              label: MaterialLocalizations.of(context).closeButtonLabel,
                              child: GlassCircle(
                                size: AppDimens.iconButtonSize,
                                tint: AppColors.surfaceMuted,
                                tintOpacity: 1,
                                onTap: () => context.go('/home'),
                                child: const Icon(Icons.close, color: AppColors.textMain),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleAvatar(radius: 26, backgroundColor: AppColors.tan, child: Icon(Icons.check, color: AppColors.green, size: 28)),
                            const SizedBox(height: 14),
                            Text(context.t('allSetTitle'), style: context.type.hero),
                            const SizedBox(height: 6),
                            Text(context.t('bothSignedSubtitle'), style: context.type.heroSubtitle),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
                        child: Row(
                          children: List.generate(4, (i) => Expanded(
                                child: Container(
                                  margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 6),
                                  height: 4,
                                  decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(2)),
                                ),
                              )),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(listing.title(isAr), style: context.type.cardTitle),
                            Text(listing.locationLineFor(isAr), style: context.type.small.copyWith(color: AppColors.rustText)),
                            const SizedBox(height: 8),
                            RichText(
                              textScaler: MediaQuery.textScalerOf(context),
                              text: TextSpan(
                                children: [
                                  TextSpan(text: '${deal.agreedRent} ${isAr ? 'دينار' : 'JOD'} ', style: context.type.priceMedium),
                                  TextSpan(text: '${context.t('perMonth')} · ${context.count('months', deal.leaseDurationMonths)}', style: context.type.small),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('signatures'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _SignatureRow(
                              name: listing.ownerName,
                              roleLabel: context.t('landlord'),
                              initials: listing.ownerInitials,
                              time: deal.ownerSignedAt!,
                            ),
                            const Divider(height: 1),
                            _SignatureRow(
                              name: context.t('you'),
                              roleLabel: context.t('tenant'),
                              initials: deal.tenantInitials,
                              time: deal.tenantSignedAt!,
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('contractRecord'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            KeyValueRow(label: context.t('contractNo'), value: deal.contractNumber ?? '', ltrValue: true),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: SpacedLine(
                                children: [
                                  Text(context.t('statusLabel'), style: context.type.bodyMuted),
                                  Text(
                                    context.t('startsOn', {'date': ltr('${deal.leaseStart.day}/${deal.leaseStart.month}/${deal.leaseStart.year}')}),
                                    style: context.type.chip.copyWith(color: AppColors.badgeGreenText),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(context.t('contractFingerprint'), style: context.type.small),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(10)),
                                    child: LtrText(shortHash, style: context.type.small.copyWith(fontFamily: 'monospace', color: AppColors.textMain)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Semantics(
                                  button: true,
                                  label: context.t('copy'),
                                  child: Material(
                                    color: AppColors.segmentBg,
                                    borderRadius: BorderRadius.circular(10),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: deal.contractHash!));
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('copied'))));
                                      },
                                      child: SizedBox(
                                        width: AppDimens.iconButtonSize,
                                        height: AppDimens.iconButtonSize,
                                        child: const Icon(Icons.copy_outlined, size: 18),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(context.t('fingerprintNote'), style: context.type.small),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('whatHappensNext'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _NextStepRow(number: 1, title: context.t('moveInPhotos'), desc: context.t('moveInPhotosDesc')),
                            const Divider(height: 1),
                            _NextStepRow(number: 2, title: context.t('rentReminders'), desc: context.t('rentRemindersDesc')),
                            const Divider(height: 1),
                            _NextStepRow(
                              number: 3,
                              title: context.t('renewalNotices'),
                              desc: ltr('90, 30 ') + context.t('renewalNoticesDesc', {'date': ltr('${deal.leaseEnd.day}/${deal.leaseEnd.month}/${deal.leaseEnd.year}')}),
                              showDivider: false,
                            ),
                          ],
                        ),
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
              child: Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: context.t('downloadPdf'),
                      onPressed: () => _downloadPdf(context, deal),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: context.t('viewMyRental'),
                      onPressed: () => context.go('/rentals'),
                    ),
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

Future<void> _downloadPdf(BuildContext context, Deal deal) async {
  try {
    await ContractPdfService.shareContractPdf(deal, isAr: true);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('somethingWentWrong'))));
    }
  }
}

class _SignatureRow extends StatelessWidget {
  final String name;
  final String roleLabel;
  final String initials;
  final DateTime time;
  final bool showDivider;
  const _SignatureRow({required this.name, required this.roleLabel, required this.initials, required this.time, this.showDivider = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          AvatarInitials(initials: initials, radius: 18),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: context.type.cardTitleMedium),
                Text(
                  '$roleLabel · ${ltr('${time.day}/${time.month}/${time.year}, ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}')}',
                  style: context.type.small,
                ),
              ],
            ),
          ),
          const Icon(Icons.check_circle, color: AppColors.badgeGreenText),
        ],
      ),
    );
  }
}

class _NextStepRow extends StatelessWidget {
  final int number;
  final String title;
  final String desc;
  final bool showDivider;
  const _NextStepRow({required this.number, required this.title, required this.desc, this.showDivider = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 14, backgroundColor: AppColors.green, child: Text('$number', style: context.type.chip.copyWith(color: Colors.white))),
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

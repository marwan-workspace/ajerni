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
import '../../core/services/contract_pdf_service.dart';
import '../../data/mock/contract_clauses.dart';
import '../../data/models/deal.dart';

class ReviewContractScreen extends ConsumerStatefulWidget {
  const ReviewContractScreen({super.key});

  @override
  ConsumerState<ReviewContractScreen> createState() => _ReviewContractScreenState();
}

class _ReviewContractScreenState extends ConsumerState<ReviewContractScreen> {
  bool _showArabic = true;
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(localeControllerProvider);
    final contractIsAr = _showArabic;
    final deal = ref.watch(dealControllerProvider);
    if (deal == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: SafeArea(child: EmptyState(icon: Icons.description_outlined, title: context.t('noOffers'))),
      );
    }
    final listing = deal.listing;
    final clauses = buildContractClauses(deal);

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 150),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JourneyHeader(
                  title: context.t('reviewContractTitle'),
                  eyebrow: context.t('reviewStep'),
                  heroTitle: context.t('contractReadyTitle'),
                  subtitle: context.t('reviewSubtitle'),
                  totalSteps: 4,
                  currentStep: 2,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: SegmentedToggle(
                          labels: [context.t('englishLabel'), context.t('arabicLabel')],
                          selectedIndex: _showArabic ? 1 : 0,
                          onChanged: (i) => setState(() => _showArabic = i == 1),
                          backgroundOnLight: AppColors.card,
                        ),
                      ),
                      const SizedBox(height: 18),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _PartyRow(
                              roleLabel: context.t('landlord'),
                              name: listing.ownerName,
                              initials: listing.ownerInitials,
                            ),
                            const Divider(height: 1),
                            _PartyRow(
                              roleLabel: context.t('tenant'),
                              name: deal.tenantName,
                              initials: deal.tenantInitials,
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('keyTerms'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(listing.title(contractIsAr), style: context.type.cardTitleMedium),
                                  Text(
                                    '${listing.locationLineFor(contractIsAr)} · ${context.t('areaUnit', {'n': listing.areaSqm})}',
                                    style: context.type.small.copyWith(color: AppColors.rustText),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            KeyValueRow(
                              label: context.t('monthlyRent'),
                              value: '${deal.agreedRent} ${contractIsAr ? 'دينار' : 'JOD'}',
                            ),
                            KeyValueRow(
                              label: context.t('leaseTerm'),
                              value:
                                  '${deal.leaseStart.day}/${deal.leaseStart.month}/${deal.leaseStart.year} – ${deal.leaseEnd.day}/${deal.leaseEnd.month}/${deal.leaseEnd.year}',
                              ltrValue: true,
                            ),
                            KeyValueRow(label: context.t('paymentLabel'), value: context.t('monthlyOnThe1st')),
                            KeyValueRow(label: context.t('renewalReminders'), value: context.t('ninetyThirtyDays'), showDivider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.badgeAmberBg,
                          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.bolt, size: 18, color: AppColors.badgeAmberText),
                                const SizedBox(width: 8),
                                Text(context.t('utilitiesClauseTitle'), style: context.type.cardTitleMedium.copyWith(color: AppColors.badgeAmberText)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(context.t('utilitiesClauseBody'), style: context.type.small.copyWith(color: AppColors.textBody)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(context.t('fullContractText'), style: context.type.sectionHeading),
                      const SizedBox(height: 10),
                      InfoCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: List.generate(clauses.length, (i) {
                            final clause = clauses[i];
                            return Column(
                              children: [
                                ExpansionTile(
                                  shape: const Border(),
                                  collapsedShape: const Border(),
                                  iconColor: AppColors.green,
                                  collapsedIconColor: AppColors.textMuted,
                                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                                  title: Text(contractIsAr ? clause.titleAr : clause.titleEn, style: context.type.body.copyWith(fontWeight: FontWeight.w600)),
                                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  children: [
                                    Text(
                                      contractIsAr ? clause.bodyAr : clause.bodyEn,
                                      style: context.type.small,
                                      textAlign: contractIsAr ? TextAlign.right : TextAlign.left,
                                    ),
                                  ],
                                ),
                                if (i != clauses.length - 1) const Divider(height: 1, indent: 16, endIndent: 16),
                              ],
                            );
                          }),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(context.t('contractBuiltNote'), style: context.type.small),
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () => setState(() => _agreed = !_agreed),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(value: _agreed, onChanged: (v) => setState(() => _agreed = v ?? false)),
                            Expanded(child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(context.t('agreeCheckbox'), style: context.type.body))),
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
                      label: context.t('continueToSign'),
                      onPressed: _agreed
                          ? () {
                              ref.read(dealControllerProvider.notifier).agreeToContract();
                              context.push('/sign');
                            }
                          : null,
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

class _PartyRow extends StatelessWidget {
  final String roleLabel;
  final String name;
  final String initials;
  final bool showDivider;
  const _PartyRow({required this.roleLabel, required this.name, required this.initials, this.showDivider = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          AvatarInitials(initials: initials),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(roleLabel, style: context.type.small),
                Text(name, style: context.type.cardTitleMedium),
              ],
            ),
          ),
          AppBadge(label: context.t('verified'), background: AppColors.badgeGreenBg, foreground: AppColors.badgeGreenText, icon: Icons.check),
        ],
      ),
    );
  }
}

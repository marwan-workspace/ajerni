import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/models/app_user.dart' show initialsOf;
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/logo_loader.dart';
import '../../core/widgets/sticky_action_bar.dart';

/// Owner-initiated contract, started from one of their own listings
/// (My listings → Create a contract) instead of waiting on a tenant's
/// offer. Everything the listing already defines — rent, lease length,
/// landlord — comes pre-filled and locked; the only things left for the
/// owner to enter are the parts only the tenant can supply: who they are
/// and when they move in. From here the deal rejoins the normal verify →
/// review → sign flow, so nothing is final until both sides confirm.
class CreateContractFromListingScreen extends ConsumerStatefulWidget {
  final String listingId;
  const CreateContractFromListingScreen({super.key, required this.listingId});

  @override
  ConsumerState<CreateContractFromListingScreen> createState() => _CreateContractFromListingScreenState();
}

class _CreateContractFromListingScreenState extends ConsumerState<CreateContractFromListingScreen> {
  final _tenantNameController = TextEditingController();
  final _tenantPhoneController = TextEditingController();
  DateTime _moveInDate = DateTime(2026, 12, 1);
  late int _durationMonths;
  bool _durationInitialized = false;

  @override
  void dispose() {
    _tenantNameController.dispose();
    _tenantPhoneController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _moveInDate,
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2028, 12, 31),
    );
    if (picked != null) setState(() => _moveInDate = picked);
  }

  bool get _canSubmit => _tenantNameController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final listingAsync = ref.watch(listingByIdProvider(widget.listingId));

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: listingAsync.when(
        loading: () => const LogoLoadingView(),
        error: (e, _) => SafeArea(child: ErrorState(onRetry: () => ref.invalidate(listingByIdProvider(widget.listingId)))),
        data: (listing) {
          if (listing == null) {
            return SafeArea(child: EmptyState(icon: Icons.home_work_outlined, title: context.t('noResultsTitle')));
          }
          if (!_durationInitialized) {
            _durationMonths = listing.leaseDurationMonths;
            _durationInitialized = true;
          }
          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 140),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    JourneyHeader(
                      title: context.t('createContractTitle'),
                      eyebrow: context.t('createContractEyebrow'),
                      heroTitle: context.t('createContractHeroTitle'),
                      subtitle: context.t('createContractSubtitle'),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('fromYourListing'), style: context.type.cardTitleMedium),
                          const SizedBox(height: 8),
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
                                  label: context.t('monthlyRent'),
                                  value: '${listing.priceJod} ${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')}',
                                ),
                                KeyValueRow(
                                  label: context.t('leaseDuration'),
                                  value: context.count('months', _durationMonths),
                                ),
                                KeyValueRow(
                                  label: context.t('landlord'),
                                  value: listing.ownerName,
                                  showDivider: false,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(context.t('contractPrefilledNote'), style: context.type.small),
                          const SizedBox(height: 22),
                          Text(context.t('tenantDetailsTitle'), style: context.type.sectionHeading),
                          const SizedBox(height: 4),
                          Text(context.t('tenantDetailsSubtitle'), style: context.type.small),
                          const SizedBox(height: 14),
                          Text(context.t('tenantNameLabel'), style: context.type.cardTitleMedium),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _tenantNameController,
                            onChanged: (_) => setState(() {}),
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            // Clears the floating action bar when the keyboard is open.
                            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 130),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.person_outline),
                              hintText: context.t('tenantNameHint'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(context.t('tenantPhoneLabel'), style: context.type.cardTitleMedium),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _tenantPhoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 130),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.phone_outlined),
                              hintText: context.t('phoneHint'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(context.t('preferredMoveIn'), style: context.type.cardTitleMedium),
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
                            onTap: _pickDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.event_outlined),
                                suffixIcon: Icon(Icons.expand_more),
                              ),
                              child: Text(formatDay(context, _moveInDate)),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(context.t('ownerContractVerifyNote'), style: context.type.small),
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
                    label: context.t('createContractButton'),
                    onPressed: _canSubmit
                        ? () {
                            final tenantName = _tenantNameController.text.trim();
                            ref.read(dealControllerProvider.notifier).ownerStartsContract(
                                  listing: listing,
                                  tenantName: tenantName,
                                  tenantInitials: initialsOf(tenantName),
                                  rentAmount: listing.priceJod,
                                  durationMonths: _durationMonths,
                                  moveInDate: _moveInDate,
                                );
                            context.push('/verify');
                          }
                        : null,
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

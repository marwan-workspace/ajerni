import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/providers/rental_journey_providers.dart';
import '../../core/providers/deal_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/logo_loader.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/lease_terms_fields.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../data/models/app_user.dart';
import '../../data/models/listing.dart';
import '../../data/repositories/rental_offers_repository.dart';
import 'offer_screen.dart' show isFinalAnswer, offerErrorKey;

class MakeOfferScreen extends ConsumerStatefulWidget {
  final String listingId;
  const MakeOfferScreen({super.key, required this.listingId});

  @override
  ConsumerState<MakeOfferScreen> createState() => _MakeOfferScreenState();
}

class _MakeOfferScreenState extends ConsumerState<MakeOfferScreen> {
  late final TextEditingController _rentController;
  final _messageController = TextEditingController();
  int _durationMonths = 12;
  DateTime _moveInDate = defaultMoveIn();
  Listing? _listing;
  RentalOfferCommand? _pending;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rentController = TextEditingController();
    ref.read(listingRepositoryProvider).getListingById(widget.listingId).then((listing) {
      if (listing != null && mounted) {
        setState(() {
          _listing = listing;
          _rentController.text = (ref.isConnected ? listing.priceJod : listing.priceJod - 20).toString();
        });
      }
    });
  }

  @override
  void dispose() {
    _rentController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _moveInDate,
      firstDate: DateUtils.dateOnly(DateTime.now()),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked != null) setState(() => _moveInDate = picked);
  }

  /// Sends the offer to the owner. A command that got no clear answer is kept,
  /// so pressing the button again can never create a second offer.
  Future<void> _sendConnected(Listing listing) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final command = _pending ??= RentalOfferCommand.create(
        listing.id,
        RentalOfferTerms(
          monthlyRent: _rentController.text,
          startsOn: _moveInDate,
          endsOn: leaseEnd(_moveInDate, _durationMonths),
          notes: _messageController.text,
        ),
      );
      final id = await ref.connected(() => ref.read(rentalOffersRepositoryProvider).send(command));
      ref.invalidate(rentalOffersProvider);
      if (mounted) context.pushReplacement('/offers/$id');
    } catch (error) {
      if (isFinalAnswer(error)) _pending = null;
      if (mounted) setState(() => _error = offerErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send() {
    final listing = _listing;
    if (listing == null) return;
    if (ref.isConnected) {
      _sendConnected(listing);
      return;
    }
    final amount = int.tryParse(_rentController.text) ?? listing.priceJod;
    final user = ref.read(authControllerProvider);
    ref.read(dealControllerProvider.notifier).startOffer(
          listing: listing,
          tenantName: user.role == UserRole.guest ? 'Layla Haddad' : user.name,
          tenantInitials: user.role == UserRole.guest ? 'LH' : user.initials,
          amount: amount,
          durationMonths: _durationMonths,
          moveInDate: _moveInDate,
          message: _messageController.text,
        );
    context.push('/owner-offer');
  }

  String _formatDate(DateTime d, bool isAr) {
    const monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    final month = isAr ? monthsAr[d.month - 1] : monthsEn[d.month - 1];
    return '${d.day} $month ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final listing = _listing;

    return Scaffold(
      backgroundColor: AppColors.sand,
      body: listing == null
          ? const LogoLoadingView()
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      JourneyHeader(
                        title: context.t('makeOfferTitle'),
                        eyebrow: context.t('journeyOffer'),
                        heroTitle: context.t('homeOnYourTermsTitle'),
                        subtitle: context.t('offerSubtitle'),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 20, AppDimens.screenPadding, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InfoCard(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            const SizedBox(height: 22),
                            Text(context.t('yourMonthlyRent'), style: context.type.cardTitleMedium),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _rentController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.payments_outlined),
                                suffixText: '${isAr ? 'دينار' : 'JOD'} ${context.t('perMonth')}',
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(context.t('leaseDuration'), style: context.type.cardTitleMedium),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<int>(
                              initialValue: _durationMonths,
                              decoration: const InputDecoration(prefixIcon: Icon(Icons.calendar_month_outlined)),
                              items: [6, 12, 24]
                                  .map((m) => DropdownMenuItem(value: m, child: Text(context.count('months', m))))
                                  .toList(),
                              onChanged: (v) => setState(() => _durationMonths = v ?? _durationMonths),
                            ),
                            const SizedBox(height: 18),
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
                                child: Text(_formatDate(_moveInDate, isAr)),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Text(context.t('messageToOwner'), style: context.type.cardTitleMedium),
                                const SizedBox(width: 6),
                                Text(context.t('optional'), style: context.type.small),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _messageController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.only(bottom: 36),
                                  child: Icon(Icons.message_outlined),
                                ),
                                hintText: context.t('messageOptionalHint'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(context.t('agreedTermsReviewNote'), style: context.type.small),
                            const SizedBox(height: 22),
                            Text(context.t('offerAtGlance'), style: context.type.cardTitleMedium),
                            const SizedBox(height: 10),
                            InfoCard(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                children: [
                                  KeyValueRow(label: context.t('monthlyRent'), value: '${_rentController.text} ${isAr ? 'دينار' : 'JOD'}'),
                                  KeyValueRow(label: context.t('leaseDuration'), value: context.count('months', _durationMonths)),
                                  KeyValueRow(label: context.t('moveInDate'), value: _formatDate(_moveInDate, isAr), showDivider: false),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(context.t('ownerCanRespondNote'), style: context.type.small),
                            if (_error != null) ...[const SizedBox(height: 14), ErrorNote(_error!)],
                            if (_busy) const BusyBar(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: 0,
                  child: StickyActionBar(
                    child: PrimaryButton(
                      label: context.t(_pending != null && !_busy ? 'offerRetryAction' : 'sendOffer'),
                      onPressed: _busy ? null : _send,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

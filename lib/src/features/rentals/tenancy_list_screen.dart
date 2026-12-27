import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/tenancy_repository.dart';
import 'deposit_card.dart';
import 'inspection_comparison_card.dart';
import 'tenancy_form_screen.dart';

IconData tenancyIcon(TenancyArea area) => switch (area) {
  TenancyArea.rent => Icons.payments_outlined,
  TenancyArea.maintenance => Icons.build_outlined,
  TenancyArea.inspections => Icons.fact_check_outlined,
};

StatusTone tenancyTone(String status) => switch (status) {
  'reconciled' || 'completed' => StatusTone.good,
  'payment_simulated' || 'scheduled' || 'acknowledged' => StatusTone.info,
  _ => StatusTone.waiting,
};

/// Rent, repairs or inspections for one rental.
class TenancyListScreen extends ConsumerStatefulWidget {
  final String contractId;
  final TenancyArea area;
  const TenancyListScreen({super.key, required this.contractId, required this.area});

  @override
  ConsumerState<TenancyListScreen> createState() => _TenancyListScreenState();
}

class _TenancyListScreenState extends ConsumerState<TenancyListScreen> {
  final _items = <TenancyItem>[];
  RentalContract? _contract;
  String? _next;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final contract =
          _contract ?? await ref.connected(() => ref.read(contractReviewRepositoryProvider).get(widget.contractId));
      final page = await ref.connected(
        () => ref.read(tenancyRepositoryProvider).list(widget.area, widget.contractId, cursor: more ? _next : null),
      );
      if (!mounted) return;
      setState(() {
        _contract = contract;
        if (!more) _items.clear();
        _items.addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        if (error is ConnectedApiException && (error.status == 403 || error.status == 404)) {
          _items.clear();
          _contract = null;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// New entries and new states, keeping older pages already read.
  Future<void> _check() async {
    if (_busy || _contract == null) return;
    final page = await ref.connected(() => ref.read(tenancyRepositoryProvider).list(widget.area, widget.contractId));
    if (!mounted || _busy) return;
    final updated = mergeLivePage(_items, _next, page, (item) => item.id);
    setState(() {
      _items..clear()..addAll(updated.items);
      _next = updated.nextCursor;
    });
  }

  void _unavailable(Object error) => setState(() {
    _error = error;
    _items.clear();
    _contract = null;
  });

  Future<void> _open(String id) async {
    await context.push('/tenancy/${widget.area.name}/$id');
    if (mounted) await _load();
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<TenancyItem>(
      MaterialPageRoute(
        builder: (_) => TenancyFormScreen(
          area: widget.area,
          contractId: widget.contractId,
          lease: _contract == null ? null : (start: _contract!.startsOn, end: _contract!.endsOn),
        ),
      ),
    );
    if (saved != null && mounted) await _open(saved.id);
  }

  bool _mayCreate(RentalContract contract, String actor) =>
      contract.status == ContractStatus.active &&
      switch (widget.area) {
        TenancyArea.maintenance => actor == contract.tenantId,
        TenancyArea.rent => actor == contract.lessorId && contract.monthlyRent != null,
        TenancyArea.inspections => contract.includes(actor),
      };

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    final contract = _contract;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('tenancy_${widget.area.name}')),
      body: SafeArea(
        child: contract == null
            ? (_error == null
                  ? const LogoLoadingView()
                  : ErrorState(message: context.t(tenancyErrorKey(_error!)), onRetry: _load))
            : LiveRefresh(onCheck: _check, onUnavailable: _unavailable, child: RefreshIndicator(
                onRefresh: _load,
                color: AppColors.green,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenPadding,
                    AppDimens.screenPadding,
                    AppDimens.screenPadding,
                    40,
                  ),
                  children: [
                    HomeSummaryCard(propertyId: contract.propertyId),
                    const SizedBox(height: 14),
                    NoteRow(
                      context.t(
                        widget.area == TenancyArea.rent ? 'tenancySimulation' : 'tenancyHint_${widget.area.name}',
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (widget.area == TenancyArea.rent) DepositCard(contractId: contract.id),
                    if (widget.area == TenancyArea.inspections)
                      InspectionComparisonCard(contractId: contract.id, reports: List.of(_items)),
                    if (_mayCreate(contract, actor)) ...[
                      PrimaryButton(
                        label: context.t('tenancyCreate_${widget.area.name}'),
                        onPressed: _busy ? null : _create,
                      ),
                      const SizedBox(height: 22),
                    ],
                    for (final item in _items)
                      LinkCard(
                        icon: tenancyIcon(widget.area),
                        title:
                            item.title ??
                            (item.due != null
                                ? formatDay(context, item.due!)
                                : context.t('tenancyStatus_${item.status}')),
                        subtitle: switch (item) {
                          TenancyItem(rent: final String rent) => formatJod(context, rent),
                          TenancyItem(submittedAt: final DateTime time) => formatMoment(context, time),
                          _ => null,
                        },
                        trailing: widget.area == TenancyArea.inspections
                            ? null
                            : StatusBadge(context.t('tenancyStatus_${item.status}'), tone: tenancyTone(item.status)),
                        onTap: () => _open(item.id),
                      ),
                    if (_error != null)
                      ErrorState(message: context.t(tenancyErrorKey(_error!)), onRetry: _load)
                    else if (_items.isEmpty && !_busy)
                      EmptyState(icon: tenancyIcon(widget.area), title: context.t('tenancyEmpty')),
                    if (_busy) const BusyBar(),
                    if (_next != null)
                      SecondaryButton(
                        label: context.t('loadMore'),
                        onPressed: _busy ? null : () => _load(more: true),
                      ),
                    if (widget.area == TenancyArea.rent && _items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(context.t('tenancyRentFooter'), style: context.type.small),
                      ),
                  ],
                ),
              )),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';
import 'connected_deposit_ledger.dart';
import 'connected_inspection_comparison.dart';
import 'connected_inspection_photos.dart';
import 'connected_inspection_review.dart';
import 'connected_maintenance_assignment.dart';
import 'connected_maintenance_photos.dart';
import 'simulated_rent_receipt.dart';
import 'tenancy_forms.dart';

String tenancyPath(TenancyArea area, {String? contract, String? item}) => Uri(
  pathSegments: ['', 'browse', 'account', 'tenancy', area.name, ?item],
  queryParameters: contract == null ? null : {'contract': contract},
).toString();

extension on WidgetRef {
  Future<T> _request<T>(Future<T> Function() action) =>
      read(connectedAccountProvider.notifier).runAuthenticated(action);
  TenancyRepository get _tenancy => read(tenancyRepositoryProvider);
  Future<RentalContract> _contract(String id) =>
      _request(() => read(contractReviewRepositoryProvider).get(id));
}

class ConnectedTenancyScreen extends ConsumerWidget {
  const ConnectedTenancyScreen({
    super.key,
    required this.area,
    this.contract,
    this.item,
  });
  final TenancyArea area;
  final String? contract;
  final String? item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actor = account?.profile?.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('tenancy_${area.name}')),
      body: actor == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('contractSignIn'),
              action: TextButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : item != null
          ? _Item(
              key: ValueKey((account, area, item)),
              area: area,
              id: item!,
              actor: actor,
            )
          : contract != null
          ? _Items(
              key: ValueKey((account, area, contract)),
              area: area,
              contractId: contract!,
              actor: actor,
            )
          : EmptyState(
              icon: Icons.lock_outline,
              title: context.t('tenancyUnavailable'),
            ),
    );
  }
}

class _Items extends ConsumerStatefulWidget {
  const _Items({
    super.key,
    required this.area,
    required this.contractId,
    required this.actor,
  });
  final TenancyArea area;
  final String contractId;
  final String actor;

  @override
  ConsumerState<_Items> createState() => _ItemsState();
}

class _ItemsState extends ConsumerState<_Items> {
  final _items = <TenancyItem>[];
  RentalContract? _contract;
  String? _cursor;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      if (reset) {
        _items.clear();
        _contract = null;
        _cursor = null;
      }
    });
    try {
      final contract = _contract ?? await ref._contract(widget.contractId);
      if (!mounted) return;
      final page = await ref._request(
        () =>
            ref._tenancy.list(widget.area, widget.contractId, cursor: _cursor),
      );
      if (mounted) {
        setState(() {
          _contract = contract;
          _items.addAll(page.items);
          _cursor = page.nextCursor;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          if (error is ConnectedApiException &&
              (error.status == 403 || error.status == 404)) {
            _items.clear();
            _contract = null;
            _cursor = null;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(String id) async {
    await context.push(tenancyPath(widget.area, item: id));
    if (mounted) await _load(reset: true);
  }

  Future<void> _create() async {
    final record = await Navigator.of(context).push<TenancyItem>(
      MaterialPageRoute(
        builder: (_) => TenancyForm(
          area: widget.area,
          contractId: widget.contractId,
          actor: widget.actor,
        ),
      ),
    );
    if (mounted && record != null) await _open(record.id);
  }

  @override
  Widget build(BuildContext context) {
    final contract = _contract;
    final create =
        contract?.status == ContractStatus.active &&
        switch (widget.area) {
          TenancyArea.maintenance => widget.actor == contract?.tenantId,
          TenancyArea.rent =>
            widget.actor == contract?.lessorId &&
                contract?.agreementType == 'rent' &&
                contract?.monthlyRent != null,
          TenancyArea.inspections => contract?.includes(widget.actor) == true,
        };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              if (widget.area == TenancyArea.rent) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.t('tenancySimulation'),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (widget.area == TenancyArea.rent &&
                  contract?.agreementType == 'rent' &&
                  contract?.includes(widget.actor) == true)
                ConnectedDepositLedger(
                  contractId: widget.contractId,
                  actor: widget.actor,
                ),
              if (create) ...[
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _busy ? null : _create,
                  child: Text(context.t('tenancyCreate_${widget.area.name}')),
                ),
                const SizedBox(height: 12),
              ],
              if (widget.area == TenancyArea.inspections &&
                  contract?.includes(widget.actor) == true)
                ConnectedInspectionComparison(
                  contractId: widget.contractId,
                  actor: widget.actor,
                  reports: _items,
                ),
              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: colors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: colors.outlineVariant),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        8,
                        12,
                        8,
                      ),
                      title: Text(
                        item.title ?? context.t('tenancyStatus_${item.status}'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: item.title != null
                          ? Text(context.t('tenancyStatus_${item.status}'))
                          : item.due == null
                          ? null
                          : Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatShortDate(item.due!),
                            ),
                      trailing: const DirectionalIcon(Icons.chevron_right),
                      onTap: () => _open(item.id),
                    ),
                  ),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error case final Object error)
                ErrorState(
                  message: context.t(tenancyError(error)),
                  onRetry: () => _load(reset: false),
                ),
              if (!_busy && _error == null && _items.isEmpty)
                EmptyState(
                  icon: Icons.assignment_outlined,
                  title: context.t('tenancyEmpty'),
                ),
              if (!_busy && _error == null && _cursor != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => _load(reset: false),
                  child: Text(context.t('publicLoadMore')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Item extends ConsumerStatefulWidget {
  const _Item({
    super.key,
    required this.area,
    required this.id,
    required this.actor,
  });
  final TenancyArea area;
  final String id;
  final String actor;
  @override
  ConsumerState<_Item> createState() => _ItemState();
}

class _ItemState extends ConsumerState<_Item> {
  late Future<({TenancyItem item, RentalContract contract})> _data;

  @override
  void initState() {
    super.initState();
    _data = _get();
  }

  Future<({TenancyItem item, RentalContract contract})> _get() async {
    final item = await ref._request(
      () => ref._tenancy.get(widget.area, widget.id),
    );
    if (!mounted) throw const ConnectedApiException(401);
    return (item: item, contract: await ref._contract(item.contractId));
  }

  String? _next(TenancyItem item, RentalContract contract) {
    if (contract.status != ContractStatus.active) return null;
    if (widget.area == TenancyArea.rent) {
      if (widget.actor == contract.tenantId && item.status == 'due') {
        return 'simulate-payment';
      }
      if (widget.actor == contract.lessorId &&
          item.status == 'payment_simulated') {
        return 'reconcile';
      }
    }
    if (widget.area == TenancyArea.maintenance &&
        widget.actor == contract.lessorId) {
      return switch (item.status) {
        'submitted' => 'acknowledged',
        'acknowledged' => 'scheduled',
        'scheduled' => 'completed',
        _ => null,
      };
    }
    return null;
  }

  Future<void> _advance(TenancyItem item, String action) async {
    await Navigator.of(context).push<TenancyItem>(
      MaterialPageRoute(
        builder: (_) => TenancyForm(
          area: widget.area,
          contractId: item.contractId,
          actor: widget.actor,
          item: item,
          action: action,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _data = _get();
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t(tenancyError(snapshot.error!)),
          onRetry: () => setState(() {
            _data = _get();
          }),
        );
      }
      final data = snapshot.requireData;
      final item = data.item;
      final next = _next(item, data.contract);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (item.title case final String title)
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          Text(context.t('tenancyStatus_${item.status}')),
          if (item.priority case final String priority)
            Text(context.t('tenancyStatus_$priority')),
          if (item.description case final String body) Text(body),
          if (item.rent case final String amount) ...[
            Text(context.t('tenancySimulation')),
            Text(context.t('publicRentPrice', {'amount': ltr(amount)})),
          ],
          if (widget.area == TenancyArea.rent)
            SimulatedRentReceiptPanel(charge: item),
          if (item.due case final DateTime due)
            Text(
              context.t('tenancyDue', {
                'date': MaterialLocalizations.of(context).formatShortDate(due),
              }),
            ),
          if (item.scheduled case final DateTime schedule)
            Text(
              context.t('inboxViewingDeviceTime', {
                'time': formatConnectedLocalTime(context, schedule),
              }),
            ),
          for (final event in item.events)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('tenancyStatus_${event.label}')),
              subtitle: Text(
                [
                  formatConnectedLocalTime(context, event.time),
                  if (event.note case final String note) note,
                ].join('\n'),
              ),
            ),
          for (final finding in item.findings)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${finding.room} · ${finding.item}'),
              subtitle: Text(
                [
                  context.t('tenancyStatus_${finding.condition}'),
                  if (finding.note case final String note) note,
                ].join('\n'),
              ),
            ),
          if (widget.area == TenancyArea.inspections)
            ConnectedInspectionReview(
              inspectionId: item.id,
              actor: widget.actor,
            ),
          if (widget.area == TenancyArea.inspections)
            ConnectedInspectionPhotos(
              inspectionId: item.id,
              actor: widget.actor,
            ),
          if (widget.area == TenancyArea.maintenance) ...[
            ConnectedMaintenanceAssignment(
              requestId: item.id,
              actor: widget.actor,
            ),
            ConnectedMaintenancePhotos(requestId: item.id, actor: widget.actor),
          ],
          if (next == 'simulate-payment')
            OutlinedButton(
              onPressed: () => _advance(item, 'simulate-cliq'),
              child: Text(context.t('tenancyAction_simulate-cliq')),
            ),
          if (next != null)
            FilledButton(
              onPressed: () => _advance(item, next),
              child: Text(context.t('tenancyAction_$next')),
            ),
        ],
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_header.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/inspection_photos_repository.dart';
import '../../data/repositories/maintenance_photos_repository.dart';
import '../../data/repositories/tenancy_repository.dart';
import 'inspection_review_card.dart';
import 'maintenance_assignment_card.dart';
import 'photo_evidence_card.dart';
import 'tenancy_form_screen.dart';
import 'tenancy_list_screen.dart' show tenancyTone;

/// One rent charge, repair request or inspection report.
class TenancyItemScreen extends ConsumerStatefulWidget {
  final TenancyArea area;
  final String itemId;
  const TenancyItemScreen({super.key, required this.area, required this.itemId});

  @override
  ConsumerState<TenancyItemScreen> createState() => _TenancyItemScreenState();
}

class _TenancyItemScreenState extends ConsumerState<TenancyItemScreen> {
  ({TenancyItem item, RentalContract contract})? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.connected(() async {
        final item = await ref.read(tenancyRepositoryProvider).get(widget.area, widget.itemId);
        return (item: item, contract: await ref.read(contractReviewRepositoryProvider).get(item.contractId));
      });
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _check() async {
    final shown = _data;
    if (shown == null) return;
    final item = await ref.connected(() => ref.read(tenancyRepositoryProvider).get(widget.area, widget.itemId));
    // Something else, such as this person's own step, already showed newer data.
    if (!mounted || _data != shown) return;
    if (item.status != shown.item.status || item.events.length != shown.item.events.length) {
      setState(() => _data = (item: item, contract: shown.contract));
    }
  }

  /// The next step this person may take, or null.
  String? _next(TenancyItem item, RentalContract contract, String actor) {
    if (contract.status != ContractStatus.active) return null;
    final tenant = actor == contract.tenantId;
    final owner = actor == contract.lessorId;
    return switch (widget.area) {
      TenancyArea.rent => switch (item.status) {
        'due' when tenant => 'simulate-payment',
        'payment_simulated' when owner => 'reconcile',
        _ => null,
      },
      TenancyArea.maintenance when owner => switch (item.status) {
        'submitted' => 'acknowledged',
        'acknowledged' => 'scheduled',
        'scheduled' => 'completed',
        _ => null,
      },
      _ => null,
    };
  }

  Future<void> _advance(TenancyItem item, String action) async {
    await Navigator.of(context).push<TenancyItem>(
      MaterialPageRoute(
        builder: (_) =>
            TenancyFormScreen(area: widget.area, contractId: item.contractId, item: item, action: action),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return Scaffold(
        backgroundColor: AppColors.sand,
        body: _error == null
            ? const LogoLoadingView()
            : SafeArea(child: ErrorState(message: context.t(tenancyErrorKey(_error!)), onRetry: _load)),
      );
    }
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    final item = data.item;
    final next = _next(item, data.contract, actor);
    final hero = switch (item) {
      TenancyItem(title: final String title) => title,
      TenancyItem(rent: final String rent) => formatJod(context, rent),
      _ => context.t('tenancyStatus_${item.status}'),
    };
    final rows = <(String, String)>[
      if (item.due != null) ('tenancyDueLabel', formatDay(context, item.due!)),
      if (item.priority != null) ('tenancyPriority', context.t('tenancyStatus_${item.priority}')),
      if (item.scheduled != null) ('tenancyVisitLabel', formatMoment(context, item.scheduled!)),
      if (item.submittedAt != null) ('tenancySubmittedLabel', formatMoment(context, item.submittedAt!)),
    ];
    return LiveRefresh(onCheck: _check, onUnavailable: (error) => setState(() {
      _error = error;
      _data = null;
    }), child: JourneyPage(
      onRefresh: _load,
      header: JourneyHeader(
        title: context.t('tenancy_${widget.area.name}'),
        heroTitle: hero,
        subtitle: widget.area == TenancyArea.rent ? context.t('tenancySimulation') : null,
      ),
      action: next == null
          ? null
          : next == 'simulate-payment'
          ? Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: context.t('tenancyAction_simulate-cliq'),
                    onPressed: () => _advance(item, 'simulate-cliq'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: context.t('tenancyAction_simulate-payment'),
                    onPressed: () => _advance(item, next),
                  ),
                ),
              ],
            )
          : PrimaryButton(label: context.t('tenancyAction_$next'), onPressed: () => _advance(item, next)),
      children: [
        if (_error != null) ...[ErrorNote(tenancyErrorKey(_error!)), const SizedBox(height: 12)],
        HomeSummaryCard(
          propertyId: data.contract.propertyId,
          rows: [
            for (final (index, row) in rows.indexed)
              KeyValueRow(label: context.t(row.$1), value: row.$2, showDivider: index < rows.length - 1),
          ],
        ),
        const SizedBox(height: 14),
        if (widget.area != TenancyArea.inspections)
          StatusBadge(context.t('tenancyStatus_${item.status}'), tone: tenancyTone(item.status)),
        if (item.description case final String body when body.isNotEmpty) ...[
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: InfoCard(child: Text(body, style: context.type.body))),
        ],
        if (widget.area == TenancyArea.rent) _RentReceipt(charge: item),
        if (item.findings.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.t('tenancyFindings'), style: context.type.sectionHeading),
          const SizedBox(height: 10),
          for (final finding in item.findings)
            LinkCard(
              icon: Icons.meeting_room_outlined,
              title: '${finding.room} · ${finding.item}',
              subtitle: finding.note,
              trailing: StatusBadge(
                context.t('tenancyStatus_${finding.condition}'),
                tone: switch (finding.condition) {
                  'good' => StatusTone.good,
                  'damage' => StatusTone.bad,
                  _ => StatusTone.waiting,
                },
              ),
            ),
        ],
        const SizedBox(height: 14),
        if (widget.area == TenancyArea.inspections) ...[
          InspectionReviewCard(inspectionId: item.id),
          PhotoEvidenceCard(
            title: context.t('inspectionPhotosTitle'),
            sizeLimit: 5 * 1024 * 1024,
            load: () async {
              final photos = await ref.read(inspectionPhotosRepositoryProvider).list(item.id);
              return (
                canUpload: photos.canUpload,
                items: [for (final photo in photos.items) (id: photo.id, position: photo.position)],
                pending: [for (final photo in photos.pending) photo.id],
              );
            },
            read: (id) => ref.read(inspectionPhotosRepositoryProvider).read(item.id, id),
            add: (bytes, type, key) => ref.read(inspectionPhotosRepositoryProvider).add(item.id, bytes, type, key),
            finish: (id) => ref.read(inspectionPhotosRepositoryProvider).finish(item.id, id),
          ),
        ],
        if (widget.area == TenancyArea.maintenance) ...[
          MaintenanceAssignmentCard(requestId: item.id),
          PhotoEvidenceCard(
            title: context.t('maintenancePhotosTitle'),
            sizeLimit: maintenancePhotoSourceLimit,
            compress: true,
            load: () async {
              final photos = await ref.read(maintenancePhotosRepositoryProvider).list(item.id);
              return (canUpload: photos.canUpload, items: photos.items, pending: const <String>[]);
            },
            read: (id) => ref.read(maintenancePhotosRepositoryProvider).read(item.id, id),
            add: (bytes, type, key) => ref.read(maintenancePhotosRepositoryProvider).add(item.id, bytes, type, key),
          ),
        ],
        if (item.events.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.t('tenancyTimeline'), style: context.type.sectionHeading),
          const SizedBox(height: 10),
          for (final event in item.events)
            LinkCard(
              icon: Icons.check_circle_outline,
              title: context.t('tenancyStatus_${event.label}'),
              subtitle: [formatMoment(context, event.time), ?event.note].join('\n'),
            ),
        ],
      ],
    ));
  }
}

/// Shown once the owner confirmed a simulated payment.
class _RentReceipt extends StatelessWidget {
  final TenancyItem charge;
  const _RentReceipt({required this.charge});

  @override
  Widget build(BuildContext context) {
    final paid = charge.events.where((event) => event.label == 'payment_simulated').firstOrNull;
    final confirmed = charge.events.where((event) => event.label == 'reconciled').firstOrNull;
    final reference = confirmed?.id;
    if (charge.status != 'reconciled' || paid == null || confirmed == null || reference == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: ExpandableCard(
        icon: Icons.receipt_long_outlined,
        title: context.t('rentReceiptTitle'),
        initiallyExpanded: true,
        children: [
          if (paid.paymentMethod == 'cliq_demo') Text(context.t('rentReceiptCliqSimulation'), style: context.type.small),
          SelectableText(context.t('rentReceiptReference', {'id': ltr(reference)}), style: context.type.small),
          const SizedBox(height: 6),
          Text(context.t('rentReceiptPayment', {'time': formatMoment(context, paid.time)}), style: context.type.small),
          Text(
            context.t('rentReceiptReconciled', {'time': formatMoment(context, confirmed.time)}),
            style: context.type.small,
          ),
        ],
      ),
    );
  }
}

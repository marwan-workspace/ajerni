import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/paged_list.dart';
import '../../data/repositories/connected_listing_repository.dart';
import '../../data/repositories/conversation_reports_repository.dart';
import '../../data/repositories/listing_moderation_repository.dart';
import '../moderation/case_screen.dart';

class _StatusPicker extends StatelessWidget {
  final String prefix;
  final List<String> values;
  final String value;
  final ValueChanged<String> onChanged;
  const _StatusPicker({required this.prefix, required this.values, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 14),
    child: DropdownButtonFormField<String>(
      key: ValueKey((prefix, values.length, value)),
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(prefixIcon: Icon(Icons.filter_list)),
      items: [
        for (final item in values) DropdownMenuItem(value: item, child: Text(context.t('$prefix$item'))),
      ],
      onChanged: (next) => onChanged(next ?? value),
    ),
  );
}

/// Listing reports and appeals assigned to this reviewer.
class ModerationQueueTab extends ConsumerStatefulWidget {
  const ModerationQueueTab({super.key});

  @override
  ConsumerState<ModerationQueueTab> createState() => _ModerationQueueTabState();
}

class _ModerationQueueTabState extends ConsumerState<ModerationQueueTab> {
  ModerationQueue _queue = ModerationQueue.reports;
  String _status = 'submitted';

  Future<void> _open(ModerationItem item, Future<void> Function() refresh) async {
    final queue = _queue;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => CaseScreen(
          title: context.t('reportReason_${item.reason.wireName}'),
          listingId: item.propertyId,
          sections: [
            ('moderationReportDetails', item.details),
            ('moderationAppealGrounds', item.grounds),
            ('moderationOriginalDecision', item.dismissalRationale),
            ('moderationRationale', item.rationale),
          ],
          decisions: item.status == 'submitted'
              ? {for (final decision in queue.decisions) decision: 'moderationDecide_$decision'}
              : const {},
          decide: (decision, rationale) =>
              ref.read(listingModerationRepositoryProvider).decide(queue, item.id, decision, rationale),
        ),
      ),
    );
    if (changed == true && mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SegmentedToggle(
        labels: [for (final queue in ModerationQueue.values) context.t('moderation_${queue.name}')],
        selectedIndex: _queue.index,
        onChanged: (index) => setState(() {
          _queue = ModerationQueue.values[index];
          _status = 'submitted';
        }),
      ),
      const SizedBox(height: 14),
      _StatusPicker(
        prefix: _queue == ModerationQueue.reports ? 'reportStatus_' : 'appealStatus_',
        values: _queue.statuses,
        value: _status,
        onChanged: (status) => setState(() => _status = status),
      ),
      Expanded(
        child: PagedList<ModerationItem>(
          key: ValueKey((_queue, _status)),
          load: (cursor) => ref.read(listingModerationRepositoryProvider).list(_queue, _status, cursor: cursor),
          emptyIcon: Icons.flag_outlined,
          emptyKey: 'moderationEmpty',
          itemBuilder: (context, item, refresh) => LinkCard(
            icon: Icons.flag_outlined,
            title: context.t('reportReason_${item.reason.wireName}'),
            subtitle: [formatDay(context, item.createdAt.toLocal()), ?item.details].join('\n'),
            onTap: () => _open(item, refresh),
          ),
        ),
      ),
    ],
  );
}

/// False Listings Detection: a fixed exact-photo rule whose matches a person
/// reviews. It never changes a listing by itself.
class FalseListingsTab extends ConsumerWidget {
  const FalseListingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PagedList<FalseListingSignal>(
    load: (_) async =>
        (items: await ref.read(listingModerationRepositoryProvider).falseListingSignals(), nextCursor: null),
    emptyIcon: Icons.verified_outlined,
    emptyKey: 'falseListingsEmpty',
    header: Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.t('falseListingsTitle'), style: context.type.sectionHeading),
          const SizedBox(height: 6),
          NoteRow(context.t('falseListingsExplanation'), icon: Icons.rule_outlined),
        ],
      ),
    ),
    itemBuilder: (context, signal, _) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t(signal.similarPhotos
                  ? 'falseListingsSimilarPhotos'
                  : signal.sharedGallery
                  ? 'falseListingsSharedGallery'
                  : 'falseListingsSamePhoto'),
              style: context.type.cardTitleMedium,
            ),
            const SizedBox(height: 8),
            StatusBadge(context.t('falseListingsEvidenceBadge')),
            const SizedBox(height: 8),
            Text(context.t(signal.similarPhotos ? 'falseListingsSimilarDetail' : 'falseListingsReasonDetail'), style: context.type.small),
            const SizedBox(height: 12),
            for (final listing in [signal.first, signal.second])
              LinkCard(
                icon: Icons.apartment_outlined,
                title: bilingualTitle(listing.title, arabic: context.isAr),
                subtitle: listing.city,
                onTap: () => openListing(context, listing.id),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Account and message reports plus the simulated identity and ownership queues.
class SafetyTab extends StatelessWidget {
  const SafetyTab({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 0, AppDimens.screenPadding, 40),
    children: [
      LinkCard(
        icon: Icons.forum_outlined,
        title: context.t('conversationReportsTitle'),
        subtitle: context.t('conversationReportReviewQueue'),
        onTap: () => context.push('/admin/conversation-reports'),
      ),
      LinkCard(
        icon: Icons.badge_outlined,
        title: context.t('simulatedIdentityQueue'),
        subtitle: context.t('demoIdentityTitle'),
        onTap: () => context.push('/admin/identity'),
      ),
      LinkCard(
        icon: Icons.apartment_outlined,
        title: context.t('simulatedOwnershipQueue'),
        subtitle: context.t('simulatedOwnershipTitle'),
        onTap: () => context.push('/admin/ownership'),
      ),
      const SizedBox(height: 6),
      NoteRow(context.t('staffChecks')),
    ],
  );
}

class ConversationReportQueueScreen extends ConsumerStatefulWidget {
  const ConversationReportQueueScreen({super.key});

  @override
  ConsumerState<ConversationReportQueueScreen> createState() => _ConversationReportQueueScreenState();
}

class _ConversationReportQueueScreenState extends ConsumerState<ConversationReportQueueScreen> {
  String _status = 'submitted';

  Future<void> _open(ConversationReport item, Future<void> Function() refresh) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => CaseScreen(
          title: context.t('reportReason_${item.reason}'),
          sections: [
            ('reportedMessageLabel', item.evidence),
            ('moderationReportDetails', item.details),
            ('reportedAccountLabel', item.subjectId),
            ('moderationRationale', item.rationale),
          ],
          decisions: item.status == 'submitted'
              ? const {
                  'dismissed': 'conversationReportDecision_dismissed',
                  'escalated': 'conversationReportDecision_escalated',
                }
              : const {},
          decide: (decision, rationale) =>
              ref.read(conversationReportsRepositoryProvider).decide(item.id, decision, rationale),
        ),
      ),
    );
    if (changed == true && mounted) await refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(title: context.t('conversationReportsTitle')),
    body: SafeArea(
      child: Column(
        children: [
          const SizedBox(height: AppDimens.screenPadding),
          _StatusPicker(
            prefix: 'reportStatus_',
            values: const ['submitted', 'dismissed', 'escalated'],
            value: _status,
            onChanged: (status) => setState(() => _status = status),
          ),
          Expanded(
            child: PagedList<ConversationReport>(
              key: ValueKey(_status),
              load: (cursor) =>
                  ref.read(conversationReportsRepositoryProvider).list(staff: true, status: _status, cursor: cursor),
              emptyIcon: Icons.forum_outlined,
              emptyKey: 'conversationReportsEmpty',
              itemBuilder: (context, item, refresh) => LinkCard(
                icon: item.kind == 'message' ? Icons.chat_bubble_outline : Icons.person_outline,
                title: context.t('reportReason_${item.reason}'),
                subtitle: context.t(item.kind == 'message' ? 'conversationReportMessage' : 'conversationReportAccount'),
                onTap: () => _open(item, refresh),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

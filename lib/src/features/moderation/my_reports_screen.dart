import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/paged_list.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/conversation_reports_repository.dart';
import '../../data/repositories/listing_reports_repository.dart';

StatusTone reportTone(String status) => switch (status) {
  'submitted' => StatusTone.waiting,
  'escalated' => StatusTone.info,
  _ => StatusTone.bad,
};

/// Reports the signed-in person sent, with their outcome and appeals.
class MyReportsScreen extends ConsumerStatefulWidget {
  const MyReportsScreen({super.key});

  @override
  ConsumerState<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends ConsumerState<MyReportsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(title: context.t('hubReports')),
    body: SafeArea(
      child: !ref.isConnected
          ? EmptyState(icon: Icons.flag_outlined, title: context.t('hubReports'), body: context.t('needsConnection'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppDimens.screenPadding),
                  child: SegmentedToggle(
                    labels: [context.t('adminListings'), context.t('navMessages')],
                    selectedIndex: _tab,
                    onChanged: (index) => setState(() => _tab = index),
                  ),
                ),
                Expanded(
                  child: _tab == 0
                      ? PagedList<ListingReportReceipt>(
                          key: const ValueKey('listings'),
                          load: (cursor) => ref.read(listingReportsRepositoryProvider).list(cursor: cursor),
                          emptyIcon: Icons.flag_outlined,
                          emptyKey: 'listingReportsEmpty',
                          itemBuilder: (context, report, refresh) => LinkCard(
                            icon: Icons.flag_outlined,
                            title: context.t('reportReason_${report.reason.wireName}'),
                            subtitle: formatDay(context, report.createdAt.toLocal()),
                            trailing: StatusBadge(
                              context.t('reportStatus_${report.status.name}'),
                              tone: reportTone(report.status.name),
                            ),
                            onTap: () async {
                              final changed = await Navigator.of(
                                context,
                              ).push<bool>(MaterialPageRoute(builder: (_) => _AppealScreen(report: report)));
                              if (changed == true) await refresh();
                            },
                          ),
                        )
                      : PagedList<ConversationReport>(
                          key: const ValueKey('messages'),
                          load: (cursor) =>
                              ref.read(conversationReportsRepositoryProvider).list(staff: false, cursor: cursor),
                          emptyIcon: Icons.forum_outlined,
                          emptyKey: 'conversationReportsEmpty',
                          itemBuilder: (context, report, _) => LinkCard(
                            icon: report.kind == 'message' ? Icons.chat_bubble_outline : Icons.person_outline,
                            title: context.t('reportReason_${report.reason}'),
                            subtitle: report.details,
                            trailing: StatusBadge(
                              context.t('reportStatus_${report.status}'),
                              tone: reportTone(report.status),
                            ),
                          ),
                        ),
                ),
              ],
            ),
    ),
  );
}

/// One listing report. A dismissed report can be appealed once.
class _AppealScreen extends ConsumerStatefulWidget {
  final ListingReportReceipt report;
  const _AppealScreen({required this.report});

  @override
  ConsumerState<_AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends ConsumerState<_AppealScreen> {
  ListingAppealStatus? _appeal;
  bool _loaded = false;
  bool _busy = false;
  String? _error;

  ListingReportsRepository get _repository => ref.read(listingReportsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<ListingAppealStatus?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    var stale = false;
    try {
      final appeal = await ref.connected(action);
      if (mounted) {
        setState(() {
          _appeal = appeal;
          _loaded = true;
        });
      }
    } catch (error) {
      stale = error is ConnectedApiException && error.status == 409;
      if (mounted) setState(() => _error = stale ? 'listingReportChanged' : 'connectedAccountError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Another device may have appealed first: show that appeal instead.
    if (stale && !_loaded && mounted) await _load();
  }

  Future<void> _load() => _run(() => _repository.appeal(widget.report.id));

  Future<void> _submit() async {
    final grounds = await askForNote(
      context,
      title: context.t('listingAppealAction'),
      label: context.t('listingAppealGrounds'),
      required: true,
    );
    if (grounds == null || !mounted) return;
    await _run(() => _repository.submitAppeal(widget.report.id, grounds));
    if (mounted && _error == null) showNotice(context, 'listingReportRecorded');
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final appeal = _appeal;
    final mayAppeal = _loaded && appeal == null && report.status == ListingReportStatus.dismissed;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('listingAppealTitle')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimens.screenPadding),
          children: [
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('reportReason_${report.reason.wireName}'), style: context.type.cardTitle),
                  const SizedBox(height: 4),
                  Text(formatDay(context, report.createdAt.toLocal()), style: context.type.small),
                  const SizedBox(height: 12),
                  StatusBadge(context.t('reportStatus_${report.status.name}'), tone: reportTone(report.status.name)),
                  if (appeal != null) ...[
                    const SizedBox(height: 8),
                    StatusBadge(context.t('appealStatus_${appeal.wireName}'), tone: reportTone(appeal.wireName)),
                  ],
                ],
              ),
            ),
            if (_busy) const BusyBar(),
            if (_error != null) ...[
              const SizedBox(height: 14),
              ErrorNote(_error!),
              TextLinkButton(label: context.t('retry'), onPressed: _busy ? null : _load),
            ],
            if (mayAppeal) ...[
              const SizedBox(height: 18),
              PrimaryButton(label: context.t('listingAppealAction'), onPressed: _busy ? null : _submit),
            ],
          ],
        ),
      ),
    );
  }
}

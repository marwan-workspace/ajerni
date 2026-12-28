import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../data/repositories/connected_messaging.dart';
import '../../data/repositories/listing_viewings_repository.dart';

String _viewingErrorKey(Object error) => switch (error) {
  FormatException() || ConnectedApiException(status: 400) => 'viewingInvalid',
  ConnectedApiException(status: 403) => 'viewingForbidden',
  ConnectedApiException(status: 404) => 'inboxViewingUnavailable',
  ConnectedApiException(status: 409) => 'viewingConflict',
  ConnectedApiException(status: 429) => 'connectedTryLater',
  _ => 'viewingRetryNotice',
};

/// The viewings two people arranged in one conversation. The prospective
/// tenant asks for a time; the owner confirms or declines it.
class ViewingsScreen extends ConsumerStatefulWidget {
  final String conversationId;
  const ViewingsScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ViewingsScreen> createState() => _ViewingsScreenState();
}

class _ViewingsScreenState extends ConsumerState<ViewingsScreen> {
  final _items = <PrivateViewing>[];
  Conversation? _conversation;
  String? _next;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _failed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = null;
    });
    try {
      final conversation = await ref
          .read(authControllerProvider.notifier)
          .authenticated((account) => MessagingRepository(account).find(widget.conversationId));
      final page = await ref.connected(() => ref.read(listingViewingsRepositoryProvider).list(widget.conversationId));
      if (!mounted) return;
      setState(() {
        _conversation = conversation;
        _items
          ..clear()
          ..addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (error) {
      if (mounted) setState(() => _failed = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _check() async {
    if (_conversation == null || _loading || _loadingMore) return;
    final page = await ref.connected(() => ref.read(listingViewingsRepositoryProvider).list(widget.conversationId));
    if (!mounted || _loading || _loadingMore) return;
    final updated = mergeLivePage(_items, _next, page, (item) => item.id);
    setState(() {
      _items..clear()..addAll(updated.items);
      _next = updated.nextCursor;
    });
  }

  Future<void> _more() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.connected(
        () => ref.read(listingViewingsRepositoryProvider).list(widget.conversationId, cursor: _next),
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _next = page.nextCursor;
      });
    } catch (_) {
      if (mounted) showNotice(context, 'connectedAccountError');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    final conversation = _conversation;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('viewingsTitle')),
      body: SafeArea(
        child: _loading && conversation == null
            ? const LogoLoadingView()
            : _failed != null || conversation == null
            ? ErrorState(message: context.t('viewingLoadFailed'), onRetry: _load)
            : LiveRefresh(onCheck: _check, onUnavailable: (error) => setState(() => _failed = error), child: RefreshIndicator(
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
                    HomeSummaryCard(propertyId: conversation.propertyId),
                    const SizedBox(height: 20),
                    if (conversation.inquirerId == actor) ...[
                      _RequestViewing(
                        conversationId: conversation.id,
                        onSent: (viewing) => setState(() {
                          _items.removeWhere((item) => item.id == viewing.id);
                          _items.insert(0, viewing);
                        }),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (_items.isEmpty)
                      EmptyState(icon: Icons.event_outlined, title: context.t('viewingEmpty'))
                    else
                      Text(context.t('viewingsTitle'), style: context.type.sectionHeading),
                    const SizedBox(height: 10),
                    for (final viewing in _items)
                      _ViewingCard(
                        key: ValueKey(viewing.id),
                        viewing: viewing,
                        actor: actor,
                        onChanged: (updated) => setState(
                          () => _items[_items.indexWhere((item) => item.id == updated.id)] = updated,
                        ),
                      ),
                    if (_next != null)
                      SecondaryButton(label: context.t('loadMore'), onPressed: _loadingMore ? null : _more),
                  ],
                ),
              )),
      ),
    );
  }
}

/// A single viewing, opened from a notification.
class ViewingScreen extends ConsumerStatefulWidget {
  final String viewingId;
  const ViewingScreen({super.key, required this.viewingId});

  @override
  ConsumerState<ViewingScreen> createState() => _ViewingScreenState();
}

class _ViewingScreenState extends ConsumerState<ViewingScreen> {
  PrivateViewing? _viewing;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final viewing = await ref.connected(() => ref.read(listingViewingsRepositoryProvider).get(widget.viewingId));
      if (mounted) setState(() => _viewing = viewing);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _check() async {
    final viewing = await ref.connected(() => ref.read(listingViewingsRepositoryProvider).get(widget.viewingId));
    if (mounted && viewing.status != _viewing?.status) setState(() => _viewing = viewing);
  }

  @override
  Widget build(BuildContext context) {
    final viewing = _viewing;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('inboxViewingTitle')),
      body: SafeArea(
        child: _failed
            ? ErrorState(message: context.t('inboxViewingUnavailable'), onRetry: _load)
            : viewing == null
            ? const LogoLoadingView()
            : LiveRefresh(onCheck: _check, onUnavailable: (_) => setState(() => _failed = true), child: ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  _ViewingCard(
                    viewing: viewing,
                    actor: ref.watch(authControllerProvider.select((user) => user.id)),
                    onChanged: (updated) => setState(() => _viewing = updated),
                  ),
                ],
              )),
      ),
    );
  }
}

class _RequestViewing extends ConsumerStatefulWidget {
  final String conversationId;
  final ValueChanged<PrivateViewing> onSent;
  const _RequestViewing({required this.conversationId, required this.onSent});

  @override
  ConsumerState<_RequestViewing> createState() => _RequestViewingState();
}

class _RequestViewingState extends ConsumerState<_RequestViewing> {
  DateTime? _time;
  int _minutes = 30;
  ViewingSubmission? _pending;
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    final now = DateTime.now();
    final start = _time ?? now.add(const Duration(days: 1));
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: now,
      lastDate: now.add(const Duration(days: 180)),
    );
    if (day == null || !mounted) return;
    final clock = await showTimePicker(
      context: context,
      initialTime: _time == null ? const TimeOfDay(hour: 16, minute: 0) : TimeOfDay.fromDateTime(start),
    );
    if (clock == null || !mounted) return;
    setState(() {
      _time = DateTime(day.year, day.month, day.day, clock.hour, clock.minute);
      _error = _time!.isAfter(DateTime.now()) ? null : 'viewingInvalid';
    });
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final time = _time;
      if (time == null) throw const FormatException('No viewing time');
      final submission = _pending ??= ViewingSubmission(
        conversationId: widget.conversationId,
        startsAt: time,
        duration: _minutes,
      );
      final viewing = await ref.connected(() => ref.read(listingViewingsRepositoryProvider).request(submission));
      if (!mounted) return;
      setState(() {
        _pending = null;
        _time = null;
      });
      widget.onSent(viewing);
      showNotice(context, 'viewingRequestSent');
    } catch (error) {
      if (error is FormatException || (error is ConnectedApiException && error.status < 500)) _pending = null;
      if (mounted) setState(() => _error = _viewingErrorKey(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = _time;
    final locked = _busy || _pending != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('viewingRequest'), style: context.type.sectionHeading),
        const SizedBox(height: 10),
        PickerField(
          icon: Icons.event_outlined,
          value: time == null ? null : formatMoment(context, time),
          hint: context.t('viewingChooseTime'),
          onTap: locked ? null : _pick,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _minutes,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.schedule)),
          items: [
            for (final n in [15, 30, 45, 60, 90, 120])
              DropdownMenuItem(value: n, child: Text(context.t('inboxViewingMinutes', {'minutes': n}))),
          ],
          onChanged: locked ? null : (value) => setState(() => _minutes = value ?? _minutes),
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorNote(_error!)],
        const SizedBox(height: 16),
        PrimaryButton(
          label: context.t(_pending != null ? 'viewingRetry' : 'viewingRequest'),
          onPressed: _busy || time == null ? null : _send,
        ),
      ],
    );
  }
}

class _ViewingCard extends ConsumerStatefulWidget {
  final PrivateViewing viewing;
  final String actor;
  final ValueChanged<PrivateViewing> onChanged;
  const _ViewingCard({super.key, required this.viewing, required this.actor, required this.onChanged});

  @override
  ConsumerState<_ViewingCard> createState() => _ViewingCardState();
}

class _ViewingCardState extends ConsumerState<_ViewingCard> {
  bool _busy = false;
  String? _error;

  Future<void> _decide(ViewingAction action) async {
    if (_busy) return;
    if (action != ViewingAction.confirm) {
      final ok = await confirmAction(
        context,
        title: context.t('viewingDecision_${action.name}'),
        body: context.t('viewingConfirmDecision'),
        destructive: true,
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repository = ref.read(listingViewingsRepositoryProvider);
    try {
      final updated = await ref.connected(() => repository.decide(widget.viewing.id, action));
      if (mounted) widget.onChanged(updated);
    } catch (error) {
      if (mounted) setState(() => _error = _viewingErrorKey(error));
      try {
        final latest = await ref.connected(() => repository.get(widget.viewing.id));
        if (mounted) widget.onChanged(latest);
      } catch (_) {
        // Keep showing the last known state with the error above.
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewing = widget.viewing;
    final actions = viewing.availableActions(widget.actor, DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_outlined, color: AppColors.green),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatMoment(context, viewing.startsAt), style: context.type.cardTitleMedium),
                      Text(
                        context.t('inboxViewingMinutes', {'minutes': viewing.durationMinutes}),
                        style: context.type.small,
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  context.t('viewingState_${viewing.status.name}'),
                  tone: switch (viewing.status) {
                    ViewingStatus.confirmed => StatusTone.good,
                    ViewingStatus.requested => StatusTone.waiting,
                    _ => StatusTone.bad,
                  },
                ),
              ],
            ),
            if (_error != null) ...[const SizedBox(height: 10), ErrorNote(_error!)],
            if (_busy) const BusyBar(),
            if (actions.contains(ViewingAction.confirm)) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: context.t('viewingDecision_decline'),
                      onPressed: _busy ? null : () => _decide(ViewingAction.decline),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: context.t('viewingDecision_confirm'),
                      onPressed: _busy ? null : () => _decide(ViewingAction.confirm),
                    ),
                  ),
                ],
              ),
            ] else if (actions.contains(ViewingAction.cancel))
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextLinkButton(
                  label: context.t('viewingDecision_cancel'),
                  onPressed: _busy ? null : () => _decide(ViewingAction.cancel),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_moderation_repository.dart';
import '../auth/connected_account_screen.dart';
import '../listing/public_discovery_screen.dart';
import 'false_listing_signals_screen.dart';

final _moderationAccess = FutureProvider.autoDispose<bool>((ref) async {
  final account = ref.watch(connectedAccountProvider);
  if (account?.profile == null) return false;
  final repository = ref.watch(listingModerationRepositoryProvider);
  try {
    return await ref
        .read(connectedAccountProvider.notifier)
        .runAuthenticated(repository.hasAccess);
  } on ConnectedApiException catch (error) {
    if (error.status == 401 || error.status == 403) return false;
    rethrow;
  }
});

class ListingModerationTile extends ConsumerWidget {
  const ListingModerationTile({super.key, this.staff = false});
  final bool staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    if (actor == null || ref.watch(_moderationAccess).asData?.value != true) {
      return const SizedBox.shrink();
    }
    return ListTile(
      leading: const Icon(Icons.gavel_outlined),
      title: Text(context.t('moderationTitle')),
      subtitle: staff ? Text(context.t('staffListingHelp')) : null,
      trailing: staff ? const DirectionalIcon(Icons.chevron_right) : null,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListingModerationScreen(actorId: actor),
        ),
      ),
    );
  }
}

class ListingModerationScreen extends ConsumerStatefulWidget {
  const ListingModerationScreen({super.key, required this.actorId});

  final String actorId;

  @override
  ConsumerState<ListingModerationScreen> createState() =>
      _ModerationScreenState();
}

class _ModerationScreenState extends ConsumerState<ListingModerationScreen> {
  ModerationQueue _queue = ModerationQueue.reports;
  String _status = 'submitted';

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('moderationTitle')),
      body: actor != widget.actorId
          ? Center(child: Text(context.t('connectedSignIn')))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final queue in ModerationQueue.values)
                            ChoiceChip(
                              label: Text(
                                context.t('moderation_${queue.name}'),
                              ),
                              selected: _queue == queue,
                              onSelected: (_) => setState(() {
                                _queue = queue;
                                _status = 'submitted';
                              }),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => FalseListingSignalsScreen(
                                  actorId: widget.actorId,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.flag_outlined),
                            label: Text(context.t('falseListingsTitle')),
                          ),
                          // Full-width so long Arabic labels at large text
                          // scales are ellipsized instead of overflowing.
                          SizedBox(
                            width: double.infinity,
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _status,
                              items: [
                                for (final status in _queue.statuses)
                                  DropdownMenuItem(
                                    value: status,
                                    child: Text(
                                      context.t('moderationStatus_$status'),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (status) {
                                if (status != null) {
                                  setState(() => _status = status);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _ModerationList(
                    key: ValueKey((widget.actorId, _queue, _status)),
                    actorId: widget.actorId,
                    queue: _queue,
                    status: _status,
                  ),
                ),
              ],
            ),
    );
  }
}

class _ModerationList extends ConsumerStatefulWidget {
  const _ModerationList({
    super.key,
    required this.actorId,
    required this.queue,
    required this.status,
  });
  final String actorId;
  final ModerationQueue queue;
  final String status;

  @override
  ConsumerState<_ModerationList> createState() => _ModerationListState();
}

enum _DecisionResult { saved, stale, forbidden }

class _ModerationListState extends ConsumerState<_ModerationList> {
  final _items = <String, ModerationItem>{};
  String? _cursor;
  bool _loading = false;
  bool _failed = false;
  bool _forbidden = false;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final repository = ref.read(listingModerationRepositoryProvider);
      final page = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.list(
              widget.queue,
              widget.status,
              cursor: refresh ? null : _cursor,
            ),
          );
      if (!mounted) return;
      setState(() {
        if (refresh) _items.clear();
        _items.addEntries(page.items.map((item) => MapEntry(item.id, item)));
        _cursor = page.nextCursor;
      });
    } on ConnectedApiException catch (error) {
      if (!mounted) return;
      if (error.status == 403) {
        _deny();
      } else {
        setState(() => _failed = true);
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _deny() {
    setState(() {
      _items.clear();
      _cursor = null;
      _forbidden = true;
    });
    ref.invalidate(_moderationAccess);
  }

  Future<void> _open(ModerationItem item) async {
    // The dialog route outlives this list on sign-out. Capture its owner
    // before opening so a provider change cannot read a disposed State.
    final actorId = widget.actorId;
    final queue = widget.queue;
    final result = await showDialog<_DecisionResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final actor = ref.watch(connectedAccountProvider)?.profile?.id;
          if (actor != actorId) {
            return AlertDialog(
              content: Text(context.t('connectedSignIn')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    MaterialLocalizations.of(context).closeButtonLabel,
                  ),
                ),
              ],
            );
          }
          return _ModerationDetail(actorId: actorId, item: item, queue: queue);
        },
      ),
    );
    if (!mounted || result == null) return;
    if (result == _DecisionResult.forbidden) {
      _deny();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.t(
            result == _DecisionResult.saved
                ? 'moderationSaved'
                : 'moderationChanged',
          ),
        ),
      ),
    );
    await _load(refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_forbidden) return Center(child: Text(context.t('moderationDenied')));
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: () => _load(refresh: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              for (final item in _items.values)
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
                      title: Text(
                        context.t('reportReason_${item.reason.wireName}'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(item.createdAt.toLocal()),
                      ),
                      trailing: const DirectionalIcon(Icons.chevron_right),
                      onTap: _loading ? null : () => _open(item),
                    ),
                  ),
                ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_failed)
                ErrorState(
                  message: context.t('connectedAccountError'),
                  onRetry: () => _load(refresh: true),
                ),
              if (!_loading && !_failed && _items.isEmpty)
                EmptyState(
                  icon: Icons.gavel_outlined,
                  title: context.t('moderationEmpty'),
                ),
              if (!_loading && !_failed && _cursor != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _load,
                  child: Text(context.t('listingReportsMore')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModerationDetail extends ConsumerStatefulWidget {
  const _ModerationDetail({
    required this.actorId,
    required this.item,
    required this.queue,
  });
  final String actorId;
  final ModerationItem item;
  final ModerationQueue queue;

  @override
  ConsumerState<_ModerationDetail> createState() => _ModerationDetailState();
}

// Report text can be in a different language from the reviewer interface.
final _firstLetter = RegExp(r'\p{L}', unicode: true);
final _arabicLetter = RegExp(r'\p{Script=Arabic}', unicode: true);
final _latinLetter = RegExp(r'\p{Script=Latin}', unicode: true);

TextDirection? _reportDirection(String value) {
  final first = _firstLetter.firstMatch(value)?.group(0);
  if (first == null) return null;
  if (_arabicLetter.hasMatch(first)) return TextDirection.rtl;
  if (_latinLetter.hasMatch(first)) return TextDirection.ltr;
  return null;
}

class _ModerationDetailState extends ConsumerState<_ModerationDetail> {
  final _form = GlobalKey<FormState>();
  final _rationale = TextEditingController();
  TextDirection? _rationaleDirection;
  String? _decision;
  ({String decision, String rationale})? _attempt;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _rationale.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actorId ||
        !_form.currentState!.validate()) {
      return;
    }
    final attempt = _attempt ??= (
      decision: _decision!,
      rationale: _rationale.text.trim(),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repository = ref.read(listingModerationRepositoryProvider);
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.decide(
              widget.queue,
              widget.item.id,
              attempt.decision,
              attempt.rationale,
            ),
          );
      if (mounted) Navigator.pop(context, _DecisionResult.saved);
    } on ConnectedApiException catch (error) {
      if (!mounted) return;
      if (error.status == 403) {
        Navigator.pop(context, _DecisionResult.forbidden);
      } else if (error.status == 404 || error.status == 409) {
        Navigator.pop(context, _DecisionResult.stale);
      } else if (error.status == 400) {
        setState(() {
          _attempt = null;
          _error = 'moderationInvalid';
        });
      } else {
        setState(() => _error = 'moderationRetry');
      }
    } on Exception {
      if (mounted) setState(() => _error = 'moderationRetry');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final sectionLabel = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600);
    final pending = item.status == 'submitted';
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        titlePadding: const EdgeInsetsDirectional.fromSTEB(20, 24, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actionsOverflowButtonSpacing: 8,
        title: Text(context.t('reportReason_${item.reason.wireName}')),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('moderationProperty'), style: sectionLabel),
              const SizedBox(height: 6),
              Text(item.propertyId, textDirection: TextDirection.ltr),
              TextButton(
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PublicListingDetailScreen(id: item.propertyId),
                        ),
                      ),
                child: Text(context.t('moderationOpenListing')),
              ),
              for (final entry in {
                'moderationReportDetails': item.details,
                'moderationAppealGrounds': item.grounds,
                'moderationOriginalDecision': item.dismissalRationale,
                'moderationRationale': item.rationale,
              }.entries)
                if (entry.value != null) ...[
                  const SizedBox(height: 16),
                  Text(context.t(entry.key), style: sectionLabel),
                  const SizedBox(height: 6),
                  Text(
                    entry.value!,
                    textDirection: _reportDirection(entry.value!),
                    textAlign: Directionality.of(context) == TextDirection.rtl
                        ? TextAlign.right
                        : TextAlign.left,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ],
              if (pending) ...[
                const Divider(height: 40),
                DropdownButtonFormField<String>(
                  itemHeight: null,
                  initialValue: _decision,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.t('moderationDecision'),
                  ),
                  items: [
                    for (final decision in widget.queue.decisions)
                      DropdownMenuItem(
                        value: decision,
                        child: Text(context.t('moderationStatus_$decision')),
                      ),
                  ],
                  onChanged: _attempt == null
                      ? (value) => setState(() => _decision = value)
                      : null,
                  validator: (value) => value == null
                      ? context.t('moderationChooseDecision')
                      : null,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _rationale,
                  textDirection: _rationaleDirection,
                  onChanged: (value) {
                    final direction = _reportDirection(value);
                    if (direction != _rationaleDirection) {
                      setState(() => _rationaleDirection = direction);
                    }
                  },
                  readOnly: _attempt != null,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: context.t('moderationRationale'),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    return text.isEmpty || text.runes.length > 500
                        ? context.t('moderationInvalid')
                        : null;
                  },
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 18,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.t(_error!),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          if (pending)
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                context.t(
                  _attempt == null ? 'moderationSave' : 'moderationRetryAction',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

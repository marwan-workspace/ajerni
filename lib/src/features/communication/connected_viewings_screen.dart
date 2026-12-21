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
import '../../data/repositories/listing_messages_repository.dart';
import '../../data/repositories/listing_viewings_repository.dart';
import '../../data/repositories/owner_listings_repository.dart' show OwnerDraft;
import '../auth/connected_account_screen.dart';

String _error(Object error) => switch (error) {
  FormatException() || ConnectedApiException(status: 400) => 'viewingInvalid',
  ConnectedApiException(status: 403) => 'viewingForbidden',
  ConnectedApiException(status: 404) => 'inboxViewingUnavailable',
  ConnectedApiException(status: 409) => 'viewingConflict',
  _ => 'inboxLoadFailed',
};

String _when(BuildContext context, DateTime instant) => context.t(
  'inboxViewingDeviceTime',
  {'time': formatConnectedLocalTime(context, instant)},
);

extension on WidgetRef {
  Future<T> _viewings<T>(
    Future<T> Function(ListingViewingsRepository) request,
  ) => read(
    connectedAccountProvider.notifier,
  ).runAuthenticated(() => request(read(listingViewingsRepositoryProvider)));
}

class ConnectedViewingsScreen extends ConsumerWidget {
  const ConnectedViewingsScreen({
    super.key,
    this.conversationId,
    this.viewingId,
  }) : assert((conversationId == null) != (viewingId == null));
  final String? conversationId;
  final String? viewingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final profile = account?.profile;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        title: context.t(
          viewingId == null ? 'viewingsTitle' : 'inboxViewingTitle',
        ),
      ),
      body: profile == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('viewingSignInRequired'),
              action: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : viewingId == null
          ? _Viewings(
              key: ValueKey((account, conversationId)),
              conversationId: conversationId!,
              actor: profile.id,
            )
          : _ViewingDetail(
              key: ValueKey((account, viewingId)),
              id: viewingId!,
              actor: profile.id,
            ),
    );
  }
}

class _Viewings extends ConsumerStatefulWidget {
  const _Viewings({
    super.key,
    required this.conversationId,
    required this.actor,
  });
  final String conversationId;
  final String actor;

  @override
  ConsumerState<_Viewings> createState() => _ViewingsState();
}

class _ViewingsState extends ConsumerState<_Viewings> {
  final _items = <PrivateViewing>[];
  ListingConversation? _thread;
  String? _cursor;
  String? _message;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_loading) return;
    setState(() {
      if (reset) {
        _items.clear();
        _cursor = null;
        _thread = null;
      }
      _loading = true;
      _message = null;
    });
    try {
      final thread =
          _thread ??
          await ref
              .read(connectedAccountProvider.notifier)
              .runAuthenticated(
                () => ref
                    .read(listingMessagesRepositoryProvider)
                    .get(widget.conversationId),
              );
      if (!mounted) return;
      final page = await ref._viewings(
        (repo) => repo.list(widget.conversationId, cursor: _cursor),
      );
      if (!mounted) return;
      setState(() {
        _thread = thread;
        _items.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = _error(error);
        if (error is ConnectedApiException &&
            (error.status == 403 || error.status == 404)) {
          _thread = null;
          _items.clear();
          _cursor = null;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(String id) async {
    await context.push(
      '/browse/account/notifications/viewings/${Uri.encodeComponent(id)}',
    );
    if (mounted) await _load(reset: true);
  }

  Future<void> _request() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _RequestViewingForm(
          conversationId: widget.conversationId,
          actor: widget.actor,
        ),
      ),
    );
    if (mounted && id != null) await _open(id);
  }

  @override
  Widget build(BuildContext context) {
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
              if (_thread?.inquirerId == widget.actor) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _loading ? null : _request,
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(context.t('viewingRequest')),
                ),
                const SizedBox(height: 16),
              ],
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
                      leading: Icon(
                        Icons.event_outlined,
                        color: colors.primary,
                      ),
                      title: Text(
                        context.t('inbox_viewing_${item.status.name}'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(_when(context, item.startsAt)),
                      ),
                      trailing: const DirectionalIcon(Icons.chevron_right),
                      onTap: () => _open(item.id),
                    ),
                  ),
                ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_message case final String key)
                ErrorState(
                  message: context.t(key),
                  onRetry: () => _load(reset: false),
                ),
              if (!_loading && _message == null && _items.isEmpty)
                EmptyState(
                  icon: Icons.event_available,
                  title: context.t('viewingEmpty'),
                ),
              if (!_loading && _message == null && _cursor != null)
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

class _ViewingDetail extends ConsumerStatefulWidget {
  const _ViewingDetail({super.key, required this.id, required this.actor});
  final String id;
  final String actor;

  @override
  ConsumerState<_ViewingDetail> createState() => _ViewingDetailState();
}

class _ViewingDetailState extends ConsumerState<_ViewingDetail> {
  late Future<PrivateViewing> _viewing;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _viewing = _get();
  }

  Future<PrivateViewing> _get() => ref._viewings((repo) => repo.get(widget.id));

  Future<void> _decide(ViewingAction action) async {
    if (_busy) return;
    final key = 'viewingDecision_${action.name}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t(key)),
        content: Text(context.t('viewingConfirmDecision')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t(key)),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final latest = await ref._viewings(
        (repo) => repo.decide(widget.id, action),
      );
      if (mounted) {
        setState(() {
          _viewing = Future.value(latest);
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = _error(error);
        _viewing = _get();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PrivateViewing>(
    future: _viewing,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return ErrorState(
          message: context.t(_error(snapshot.error!)),
          onRetry: () => setState(() {
            _viewing = _get();
          }),
        );
      }
      final viewing = snapshot.requireData;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            context.t('inbox_viewing_${viewing.status.name}'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(_when(context, viewing.startsAt)),
          Text(
            context.t('inboxViewingMinutes', {
              'minutes': MaterialLocalizations.of(
                context,
              ).formatDecimal(viewing.durationMinutes),
            }),
          ),
          const SizedBox(height: 12),
          for (final action in viewing.availableActions(
            widget.actor,
            DateTime.now(),
          ))
            OutlinedButton(
              onPressed: _busy ? null : () => _decide(action),
              child: Text(context.t('viewingDecision_${action.name}')),
            ),
          if (_message case final String key) Text(context.t(key)),
          if (_busy) const Center(child: CircularProgressIndicator()),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _viewing = _get();
                  }),
            child: Text(context.t('inboxRefreshViewing')),
          ),
        ],
      );
    },
  );
}

class _RequestViewingForm extends ConsumerStatefulWidget {
  const _RequestViewingForm({
    required this.conversationId,
    required this.actor,
  });
  final String conversationId;
  final String actor;

  @override
  ConsumerState<_RequestViewingForm> createState() =>
      _RequestViewingFormState();
}

class _RequestViewingFormState extends ConsumerState<_RequestViewingForm> {
  final _duration = TextEditingController(text: '30');
  DateTime? _startsAt;
  ViewingSubmission? _pending;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final initial = _startsAt ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || time == null) return;
    final chosen = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (chosen.day != date.day ||
          chosen.hour != time.hour ||
          chosen.minute != time.minute) {
        _startsAt = null;
        _message = 'viewingInvalid';
      } else {
        _startsAt = chosen;
        _message = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final start = _startsAt;
      final duration = int.tryParse(OwnerDraft.normalizePrice(_duration.text));
      if (start == null || duration == null) {
        throw const FormatException('Viewing date and duration required');
      }
      final pending = _pending ??= ViewingSubmission(
        conversationId: widget.conversationId,
        startsAt: start,
        duration: duration,
      );
      final viewing = await ref._viewings((repo) => repo.request(pending));
      if (mounted) Navigator.of(context).pop(viewing.id);
    } catch (error) {
      if (!mounted) return;
      if (error is FormatException ||
          (error is ConnectedApiException && error.status < 500)) {
        _pending = null;
      }
      _message = _pending == null ? _error(error) : 'viewingRetryNotice';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final locked = _busy || _pending != null;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('viewingRequest'))),
      body: !signedIn
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('viewingSignInRequired'),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ListTile(
                  title: Text(context.t('viewingChooseTime')),
                  subtitle: _startsAt == null
                      ? null
                      : Text(_when(context, _startsAt!)),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: locked ? null : _pick,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _duration,
                  enabled: !locked,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: context.t('viewingDuration'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    context.t(
                      _pending == null ? 'viewingRequest' : 'viewingRetry',
                    ),
                  ),
                ),
                if (_busy) const Center(child: CircularProgressIndicator()),
                if (_message case final String key) Text(context.t(key)),
              ],
            ),
    );
  }
}

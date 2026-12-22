import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/private_inbox_repository.dart';
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';
import '../rentals/connected_tenancy_screen.dart';

String _kindLabel(String kind) => switch (kind) {
  'offer_received' ||
  'offer_countered' ||
  'offer_accepted' ||
  'offer_rejected' ||
  'offer_withdrawn' ||
  'message_received' ||
  'viewing_requested' ||
  'viewing_confirmed' ||
  'viewing_declined' ||
  'viewing_cancelled' ||
  'viewing_reminder' ||
  'contract_version_reviewed' ||
  'maintenance_requested' ||
  'maintenance_acknowledged' ||
  'maintenance_scheduled' ||
  'maintenance_completed' ||
  'saved_search_match' ||
  'demo_tenancy_active' ||
  'demo_renewal_draft' ||
  'renewal_proposed' ||
  'renewal_responded' ||
  'payment_due_reminder' ||
  'lease_expiry_reminder' => 'inbox_$kind',
  _ => 'inboxUnknown',
};

extension on WidgetRef {
  Future<T> _inboxRequest<T>(
    Future<T> Function(PrivateInboxRepository) request,
  ) {
    return read(
      connectedAccountProvider.notifier,
    ).runAuthenticated(() => request(read(privateInboxRepositoryProvider)));
  }
}

class ConnectedInboxScreen extends ConsumerWidget {
  const ConnectedInboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(
        title: context.t('notificationsTitle'),
        actions: [
          if (account?.profile != null)
            IconButton(
              tooltip: context.t('inboxPreferencesTitle'),
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _InboxPreferencesScreen(account: account!),
                ),
              ),
            ),
        ],
      ),
      body: account?.profile == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('inboxSignInRequired'),
              action: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : _Inbox(key: ObjectKey(account)),
    );
  }
}

class _InboxPreferencesScreen extends ConsumerStatefulWidget {
  const _InboxPreferencesScreen({required this.account});
  final ConnectedAccount account;

  @override
  ConsumerState<_InboxPreferencesScreen> createState() =>
      _InboxPreferencesScreenState();
}

class _InboxPreferencesScreenState
    extends ConsumerState<_InboxPreferencesScreen> {
  InboxPreferences? _saved;
  InboxPreferences? _draft;
  bool _busy = true;
  bool _failed = false;

  bool get _sameAccount =>
      identical(ref.read(connectedAccountProvider), widget.account);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({InboxPreferences? change}) async {
    if (!_sameAccount) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final preferences = await ref._inboxRequest(
        (repo) => change == null
            ? repo.getPreferences()
            : repo.savePreferences(change),
      );
      if (!mounted || !_sameAccount) return;
      setState(() => _saved = _draft = preferences);
    } catch (_) {
      if (mounted && _sameAccount) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(connectedAccountProvider);
    final draft = _draft;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('inboxPreferencesTitle')),
      body: !identical(account, widget.account)
          ? Center(child: Text(context.t('inboxSignInRequired')))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: LinearProgressIndicator(),
                      ),
                    if (_failed && draft == null)
                      ErrorState(
                        message: context.t('inboxPreferencesFailed'),
                        onRetry: _load,
                      ),
                    if (draft != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          context.t('inboxPreferencesHint'),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                      Material(
                        color: Theme.of(context).colorScheme.surface,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile(
                              title: Text(
                                context.t('inboxPaymentDueReminders'),
                              ),
                              value: draft.paymentDueReminders,
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() {
                                      _draft = InboxPreferences(
                                        viewingReminders:
                                            draft.viewingReminders,
                                        savedSearchAlerts:
                                            draft.savedSearchAlerts,
                                        paymentDueReminders: value,
                                      );
                                    }),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              title: Text(context.t('inboxViewingReminders')),
                              value: draft.viewingReminders,
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() {
                                      _draft = InboxPreferences(
                                        viewingReminders: value,
                                        paymentDueReminders:
                                            draft.paymentDueReminders,
                                        savedSearchAlerts:
                                            draft.savedSearchAlerts,
                                      );
                                    }),
                            ),
                            const Divider(height: 1),
                            SwitchListTile(
                              title: Text(context.t('inboxSavedSearchAlerts')),
                              value: draft.savedSearchAlerts,
                              onChanged: _busy
                                  ? null
                                  : (value) => setState(() {
                                      _draft = InboxPreferences(
                                        viewingReminders:
                                            draft.viewingReminders,
                                        savedSearchAlerts: value,
                                        paymentDueReminders:
                                            draft.paymentDueReminders,
                                      );
                                    }),
                            ),
                          ],
                        ),
                      ),
                      if (_failed)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              context.t('inboxPreferencesFailed'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed:
                            _busy ||
                                (draft.paymentDueReminders ==
                                        _saved?.paymentDueReminders &&
                                    draft.viewingReminders ==
                                        _saved?.viewingReminders &&
                                    draft.savedSearchAlerts ==
                                        _saved?.savedSearchAlerts)
                            ? null
                            : () => _load(change: draft),
                        child: Text(context.t('save')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _Inbox extends ConsumerStatefulWidget {
  const _Inbox({super.key});

  @override
  ConsumerState<_Inbox> createState() => _InboxState();
}

class _InboxState extends ConsumerState<_Inbox> {
  final _items = <InboxNotice>[];
  String? _cursor;
  String? _marking;
  bool _markingAll = false;
  bool get _busy => _loading || _marking != null || _markingAll;
  bool _unreadOnly = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_busy) return;
    setState(() {
      if (reset) {
        _items.clear();
        _cursor = null;
      }
      _loading = true;
      _failed = false;
    });
    try {
      final result = await ref._inboxRequest(
        (repo) => repo.list(unreadOnly: _unreadOnly, cursor: _cursor),
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _cursor = result.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(InboxNotice item) async {
    if (_busy) return;
    setState(() => _marking = item.id);
    try {
      final readAt = await ref._inboxRequest((repo) => repo.markRead(item.id));
      if (!mounted) return;
      setState(() {
        final index = _items.indexOf(item);
        if (index == -1) return;
        if (_unreadOnly) {
          _items.removeAt(index);
        } else {
          _items[index] = item.withReadAt(readAt);
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.t('inboxReadFailed'))));
      }
    } finally {
      if (mounted) setState(() => _marking = null);
    }
  }

  Future<void> _markAllRead() async {
    if (_busy || _items.isEmpty) return;
    final latest = _items.first.id;
    setState(() => _markingAll = true);
    try {
      await ref._inboxRequest((repo) => repo.markAllRead(latest));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('inboxReadAllFailed'))),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
    if (mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Material(
                color: colors.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: colors.outlineVariant),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SwitchListTile(
                  title: Text(context.t('inboxUnreadOnly')),
                  value: _unreadOnly,
                  onChanged: busy
                      ? null
                      : (value) {
                          setState(() => _unreadOnly = value);
                          _load(reset: true);
                        },
                ),
              ),
              if (_items.isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: busy ? null : _markAllRead,
                    child: Text(context.t('markAllRead')),
                  ),
                )
              else
                const SizedBox(height: 12),
              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: item.readAt == null
                        ? colors.primaryContainer.withValues(alpha: 0.28)
                        : colors.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(
                        color: item.readAt == null
                            ? colors.primary.withValues(alpha: 0.35)
                            : colors.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        6,
                        8,
                        6,
                      ),
                      leading: Icon(
                        item.readAt == null
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_none,
                        color: item.readAt == null
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      title: Text(
                        context.t(_kindLabel(item.kind)),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: item.readAt == null
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          formatConnectedLocalTime(context, item.createdAt),
                        ),
                      ),
                      onTap: _openNotice(item),
                      trailing: item.readAt == null
                          ? IconButton(
                              tooltip: context.t('inboxMarkRead'),
                              onPressed: busy ? null : () => _markRead(item),
                              icon: _marking == item.id
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.done),
                            )
                          : null,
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
                  message: context.t('inboxLoadFailed'),
                  onRetry: () => _load(reset: false),
                ),
              if (!_loading && !_failed && _items.isEmpty && _cursor == null)
                EmptyState(
                  icon: Icons.notifications_none,
                  title: context.t('noNotifications'),
                ),
              if (!_loading && !_failed && _cursor != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: busy ? null : () => _load(reset: false),
                  child: Text(context.t('publicLoadMore')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  VoidCallback? _openNotice(InboxNotice item) {
    final id = Uri.encodeComponent(item.resourceId);
    if (item.kind.startsWith('viewing_')) {
      return () => context.push('/browse/account/notifications/viewings/$id');
    }
    if (item.kind.startsWith('offer_')) {
      return () => context.push('/browse/account/offers/$id');
    }
    if (item.kind == 'message_received') {
      return () => context.push('/browse/account/messages/$id');
    }
    if (item.kind == 'contract_version_reviewed' ||
        item.kind == 'demo_tenancy_active' ||
        item.kind == 'demo_renewal_draft' ||
        item.kind == 'renewal_proposed' ||
        item.kind == 'renewal_responded' ||
        item.kind == 'lease_expiry_reminder') {
      return () => context.push('/browse/account/contracts/$id');
    }
    if (item.kind == 'saved_search_match') {
      return () => context.push('/browse/$id');
    }
    if (item.kind == 'payment_due_reminder') {
      return () =>
          context.push(tenancyPath(TenancyArea.rent, item: item.resourceId));
    }
    if (item.kind.startsWith('maintenance_')) {
      return () => context.push(
        tenancyPath(TenancyArea.maintenance, item: item.resourceId),
      );
    }
    return null;
  }
}

class AccountSettingsScreen extends ConsumerWidget {
  const AccountSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    if (account?.profile == null) return const ConnectedAccountScreen();
    return _InboxPreferencesScreen(account: account!);
  }
}

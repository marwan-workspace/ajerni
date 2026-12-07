import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/widgets/common_widgets.dart';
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
  'saved_search_match' => 'inbox_$kind',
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
    return Scaffold(
      appBar: AppBar(title: Text(context.t('notificationsTitle'))),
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

class _Inbox extends ConsumerStatefulWidget {
  const _Inbox({super.key});

  @override
  ConsumerState<_Inbox> createState() => _InboxState();
}

class _InboxState extends ConsumerState<_Inbox> {
  final _items = <InboxNotice>[];
  String? _cursor;
  String? _marking;
  bool _unreadOnly = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (_loading || _marking != null) return;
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
    if (_loading || _marking != null) return;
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

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _marking != null;
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('inboxUnreadOnly')),
            value: _unreadOnly,
            onChanged: busy
                ? null
                : (value) {
                    setState(() => _unreadOnly = value);
                    _load(reset: true);
                  },
          ),
          for (final item in _items)
            Card(
              child: ListTile(
                leading: Icon(
                  item.readAt == null
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none,
                ),
                title: Text(context.t(_kindLabel(item.kind))),
                subtitle: Text(
                  formatConnectedLocalTime(context, item.createdAt),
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
          if (_loading) const Center(child: CircularProgressIndicator()),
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
              onPressed: busy ? null : () => _load(reset: false),
              child: Text(context.t('publicLoadMore')),
            ),
        ],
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
    if (item.kind == 'contract_version_reviewed') {
      return () => context.push('/browse/account/contracts/$id');
    }
    if (item.kind == 'saved_search_match') {
      return () => context.push('/browse/$id');
    }
    if (item.kind.startsWith('maintenance_')) {
      return () => context.push(
        tenancyPath(TenancyArea.maintenance, item: item.resourceId),
      );
    }
    return null;
  }
}

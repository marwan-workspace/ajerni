import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_messages_repository.dart';
import '../auth/connected_account_screen.dart';
import 'connected_conversation_reports.dart';

String _threadPath(String id) =>
    '/browse/account/messages/${Uri.encodeComponent(id)}';

extension on WidgetRef {
  Future<T> _messages<T>(
    Future<T> Function(ListingMessagesRepository) action,
  ) => read(
    connectedAccountProvider.notifier,
  ).runAuthenticated(() => action(read(listingMessagesRepositoryProvider)));
}

class ConnectedContactButton extends ConsumerStatefulWidget {
  const ConnectedContactButton({super.key, required this.listingId});
  final String listingId;

  @override
  ConsumerState<ConnectedContactButton> createState() =>
      _ConnectedContactButtonState();
}

class _ConnectedContactButtonState
    extends ConsumerState<ConnectedContactButton> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final thread = await ref._messages((repo) => repo.open(widget.listingId));
      if (mounted) context.push(_threadPath(thread.id));
    } catch (error) {
      if (!mounted) return;
      final message =
          error is ConnectedApiException &&
              (error.status == 403 || error.status == 404)
          ? 'chatUnavailable'
          : 'inboxLoadFailed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.t(message))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: _busy ? null : _open,
    child: Text(context.t('chatContactOwner')),
  );
}

class ConnectedMessagesScreen extends ConsumerWidget {
  const ConnectedMessagesScreen({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actor = account?.profile?.id;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.t(id == null ? 'chatMessages' : 'chatConversation'),
        ),
      ),
      body: actor == null
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('chatSignInRequired'),
              action: FilledButton(
                onPressed: () => context.go('/browse/account'),
                child: Text(context.t('connectedAccountTitle')),
              ),
            )
          : id == null
          ? _ConversationList(key: ObjectKey(account), actor: actor)
          : _Thread(key: ValueKey((account, id)), id: id!, actor: actor),
    );
  }
}

class _ConversationList extends ConsumerStatefulWidget {
  const _ConversationList({super.key, required this.actor});
  final String actor;

  @override
  ConsumerState<_ConversationList> createState() => _ConversationListState();
}

class _ConversationListState extends ConsumerState<_ConversationList> {
  final _items = <ListingConversation>[];
  String? _cursor;
  bool _loading = false;
  bool _failed = false;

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
      }
      _loading = true;
      _failed = false;
    });
    try {
      final response = await ref._messages(
        (repo) => repo.list(cursor: _cursor),
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(response.items);
        _cursor = response.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _load(reset: true),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        for (final thread in _items)
          ListTile(
            title: Text(
              context.t(
                thread.ownerId == widget.actor
                    ? 'chatWithInquirer'
                    : 'chatWithOwner',
              ),
            ),
            subtitle: Text(
              context.t('chatListingReference', {
                'listing': ltr(thread.propertyId.split('-').first),
                'thread': ltr(thread.id.split('-').first),
              }),
            ),
            trailing: const DirectionalIcon(Icons.chevron_right),
            onTap: () => context.push(_threadPath(thread.id)),
          ),
        if (_loading) const Center(child: CircularProgressIndicator()),
        if (_failed)
          ErrorState(
            message: context.t('inboxLoadFailed'),
            onRetry: () => _load(reset: false),
          ),
        if (!_loading && !_failed && _items.isEmpty)
          EmptyState(
            icon: Icons.chat_bubble_outline,
            title: context.t('chatNoConversations'),
          ),
        if (!_loading && !_failed && _cursor != null)
          OutlinedButton(
            onPressed: () => _load(reset: false),
            child: Text(context.t('publicLoadMore')),
          ),
      ],
    ),
  );
}

class _Thread extends ConsumerStatefulWidget {
  const _Thread({super.key, required this.id, required this.actor});
  final String id;
  final String actor;

  @override
  ConsumerState<_Thread> createState() => _ThreadState();
}

class _ThreadState extends ConsumerState<_Thread> {
  final _composer = TextEditingController();
  final _items = <ListingMessage>[];
  String? _cursor;
  MessageSubmission? _pending;
  bool _loading = false;
  bool _sending = false;
  bool _accessible = false;
  String? _loadError;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  void _forgetThread() {
    _accessible = false;
    _items.clear();
    _cursor = null;
    _pending = null;
    _composer.clear();
  }

  Future<void> _load({required bool reset}) async {
    if (_loading || _sending) return;
    setState(() {
      if (reset) {
        _items.clear();
        _cursor = null;
      }
      _loading = true;
      _loadError = null;
    });
    try {
      final response = await ref._messages(
        (repo) => repo.messages(widget.id, cursor: _cursor),
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(response.items);
        _cursor = response.nextCursor;
        _accessible = true;
      });
    } catch (error) {
      if (!mounted) return;
      final missing =
          error is ConnectedApiException &&
          (error.status == 404 || error.status == 403);
      setState(() {
        if (missing) _forgetThread();
        _loadError = missing ? 'chatUnavailable' : 'inboxLoadFailed';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    if (_sending || _loading || !_accessible) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final pending = _pending ??= MessageSubmission(_composer.text);
      final message = await ref._messages(
        (repo) => repo.send(widget.id, pending),
      );
      if (!mounted) return;
      setState(() {
        _pending = null;
        _composer.clear();
        _items.removeWhere((item) => item.id == message.id);
        _items.insert(0, message);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (error is ConnectedApiException &&
            (error.status == 403 || error.status == 404)) {
          _forgetThread();
          _loadError = 'chatUnavailable';
        }
        if (error is FormatException ||
            (error is ConnectedApiException &&
                error.status < 500 &&
                error.status != 429)) {
          _pending = null;
        }
        _sendError = switch (error) {
          FormatException() ||
          ConnectedApiException(status: 400) => 'chatInvalidMessage',
          ConnectedApiException(status: 403) ||
          ConnectedApiException(status: 404) => 'chatUnavailable',
          ConnectedApiException(status: 429) => 'connectedTryLater',
          _ => 'chatNotConfirmed',
        };
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            if (_accessible)
              TextButton.icon(
                onPressed: () =>
                    context.push('${_threadPath(widget.id)}/viewings'),
                icon: const Icon(Icons.event_outlined),
                label: Text(context.t('viewingsTitle')),
              ),
            if (_accessible)
              TextButton.icon(
                onPressed: () => openConversationReport(
                  context,
                  thread: widget.id,
                  actor: widget.actor,
                ),
                icon: const Icon(Icons.flag_outlined),
                label: Text(context.t('conversationReportAccount')),
              ),
            TextButton.icon(
              onPressed: _loading || _sending ? null : () => _load(reset: true),
              icon: const Icon(Icons.refresh),
              label: Text(context.t('chatRefresh')),
            ),
          ],
        ),
        Expanded(
          child: ListView(
            reverse: true,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final message in _items)
                Align(
                  alignment: message.senderId == widget.actor
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t(
                              message.senderId == widget.actor
                                  ? 'chatYou'
                                  : 'chatOtherParty',
                            ),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          SelectableText(message.body),
                          if (_accessible && message.senderId != widget.actor)
                            TextButton(
                              onPressed: () => openConversationReport(
                                context,
                                thread: widget.id,
                                actor: widget.actor,
                                message: message.id,
                              ),
                              child: Text(
                                context.t('conversationReportMessage'),
                              ),
                            ),
                          Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatShortDate(message.createdAt.toLocal()),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (_loadError case final String key)
                ErrorState(
                  message: context.t(key),
                  onRetry: () => _load(reset: false),
                ),
              if (!_loading && _loadError == null && _items.isEmpty)
                EmptyState(
                  icon: Icons.chat_bubble_outline,
                  title: context.t('chatNoMessages'),
                ),
              if (!_loading && _loadError == null && _cursor != null)
                OutlinedButton(
                  onPressed: _sending ? null : () => _load(reset: false),
                  child: Text(context.t('chatOlder')),
                ),
            ],
          ),
        ),
        if (_accessible)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _composer,
                  enabled: !_sending && _pending == null,
                  maxLength: 4000,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(
                    labelText: context.t('chatWrite'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (_sendError case final String key) Text(context.t(key)),
                FilledButton(
                  onPressed: _loading || _sending ? null : _send,
                  child: Text(
                    context.t(_pending == null ? 'chatSend' : 'chatRetry'),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

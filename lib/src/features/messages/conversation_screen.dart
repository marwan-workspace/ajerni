import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/inbox_providers.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/logo_loader.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../data/repositories/connected_inbox.dart';
import '../../data/repositories/connected_messaging.dart';
import '../moderation/report_dialog.dart';

/// One conversation thread: the owner and the prospective tenant trading
/// real messages about a single listing (handoff section 16).
class ConversationScreen extends ConsumerStatefulWidget {
  final String conversationId;
  const ConversationScreen({super.key, required this.conversationId});

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _input = TextEditingController();
  Conversation? _conversation;
  List<ListingMessage>? _items;
  String? _next;
  bool _loading = true;
  bool _loadingMore = false;
  bool _sending = false;
  Object? _failed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<T> _call<T>(Future<T> Function(MessagingRepository repo) action) =>
      ref.read(authControllerProvider.notifier).authenticated((account) => action(MessagingRepository(account)));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = null;
    });
    try {
      final conversation = await _call((repo) => repo.find(widget.conversationId));
      final page = await _call((repo) => repo.listMessages(widget.conversationId));
      if (!mounted) return;
      setState(() {
        _conversation = conversation;
        _items = page.items;
        _next = page.nextCursor;
        _loading = false;
      });
      await _clearAlerts();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed = error;
        _loading = false;
      });
    }
  }

  /// The messages are on screen now, so their inbox alerts are read too.
  /// Best effort: a failure only leaves the dot showing.
  Future<void> _clearAlerts() async {
    try {
      await ref.read(authControllerProvider.notifier).authenticated((account) async {
        final inbox = PrivateInboxRepository(account);
        for (final notice in (await inbox.list(unreadOnly: true)).items) {
          if (notice.kind == 'message_received' && notice.resourceId == widget.conversationId) {
            await inbox.markRead(notice.id);
          }
        }
      });
      if (mounted) refreshUnread(ref);
    } on Exception catch (error) {
      debugPrint('Message alerts not cleared: ${error.runtimeType}');
    }
  }

  Future<void> _loadMore() async {
    final cursor = _next;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _call((repo) => repo.listMessages(widget.conversationId, cursor: cursor));
      if (!mounted) return;
      setState(() {
        _items = [...?_items, ...page.items];
        _next = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final sent = await _call((repo) => repo.send(widget.conversationId, body));
      if (!mounted) return;
      setState(() {
        _items = [sent, ...?_items];
        _input.clear();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('messageSendFailed'))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final myId = ref.watch(authControllerProvider.select((user) => user.id));
    final conversation = _conversation;
    final listing = conversation == null ? null : ref.watch(listingByIdProvider(conversation.propertyId)).valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(
        title: listing?.title(isAr) ?? context.t('navMessages'),
        actions: [
          IconButton(
            tooltip: context.t('viewingsTitle'),
            onPressed: conversation == null ? null : () => context.push('/conversation/${conversation.id}/viewings'),
            icon: const Icon(Icons.event_outlined),
          ),
          IconButton(
            tooltip: context.t('conversationReportAccount'),
            onPressed: conversation == null ? null : () => reportConversation(context, conversation.id),
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const LogoLoadingView()
            : _failed != null
            ? ErrorState(message: context.t('conversationsLoadFailed'), onRetry: _load)
            : Column(
                children: [
                  Expanded(child: _thread(context, myId)),
                  StickyActionBar(
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            decoration: InputDecoration(hintText: context.t('messageHint')),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton(
                          onPressed: _sending ? null : _send,
                          icon: const Icon(Icons.send, color: AppColors.green),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _thread(BuildContext context, String myId) {
    final items = _items ?? const [];
    if (items.isEmpty) {
      return EmptyState(icon: Icons.chat_bubble_outline, title: context.t('noMessagesYet'));
    }
    final hasMore = _next != null;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 14, AppDimens.screenPadding, 14),
      itemCount: items.length + (hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(onPressed: _loadingMore ? null : _loadMore, child: Text(context.t('loadMore'))),
            ),
          );
        }
        final message = items[i];
        final mine = message.senderId == myId;
        return Align(
          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: GestureDetector(
            onLongPress: mine ? null : () => reportConversation(context, widget.conversationId, messageId: message.id),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
              decoration: BoxDecoration(
                color: mine ? AppColors.green : AppColors.card,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                message.body,
                style: context.type.body.copyWith(color: mine ? Colors.white : AppColors.textMain),
              ),
            ),
          ),
        );
      },
    );
  }
}

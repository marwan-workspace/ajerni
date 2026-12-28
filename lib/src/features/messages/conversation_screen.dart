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
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/logo_loader.dart';
import '../../core/widgets/person_avatar.dart';
import '../../core/widgets/sticky_action_bar.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/connected_api.dart' show newConnectedCommandKey;
import '../../data/repositories/connected_inbox.dart';
import '../../data/repositories/connected_messaging.dart';
import '../moderation/report_dialog.dart';

final _startsArabic = RegExp(r'^[^A-Za-z\u0590-\u08FF]*[\u0590-\u08FF]');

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

  /// The message being sent; kept after a failure so trying again cannot
  /// deliver it twice.
  ({String body, String key})? _outgoing;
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

  /// Adds what arrived since the last check, above the older pages already read.
  Future<void> _check() async {
    final shown = _items;
    if (shown == null || _sending || _loadingMore) return;
    final page = await _call((repo) => repo.listMessages(widget.conversationId));
    if (!mounted || !_visible || _items != shown || _sending || _loadingMore) return;
    final known = {for (final message in shown) message.id};
    if (!page.items.any((message) => !known.contains(message.id))) return;
    final updated = mergeLivePage(shown, _next, page, (message) => message.id);
    setState(() {
      _items = updated.items;
      _next = updated.nextCursor;
    });
    await _clearAlerts();
  }

  bool get _visible {
    final state = WidgetsBinding.instance.lifecycleState;
    return (state == null || state == AppLifecycleState.resumed) &&
        (ModalRoute.isCurrentOf(context) ?? true) && TickerMode.valuesOf(context).enabled;
  }

  void _unavailable(Object error) => setState(() {
    _items = null;
    _conversation = null;
    _failed = error;
  });

  /// The messages are on screen now, so their inbox alerts are read too.
  /// Best effort: a failure only leaves the dot showing.
  Future<void> _clearAlerts() async {
    if (!_visible) return;
    try {
      await ref.read(authControllerProvider.notifier).authenticated((account) async {
        final inbox = PrivateInboxRepository(account);
        for (final notice in (await inbox.list(unreadOnly: true)).items) {
          if (!mounted || !_visible) return;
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
    final key = _outgoing?.body == body ? _outgoing!.key : newConnectedCommandKey();
    _outgoing = (body: body, key: key);
    setState(() => _sending = true);
    try {
      final sent = await _call((repo) => repo.send(widget.conversationId, body, key: key));
      _outgoing = null;
      if (!mounted) return;
      setState(() {
        _items = [sent, for (final message in _items ?? const <ListingMessage>[]) if (message.id != sent.id) message];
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
    final me = ref.watch(authControllerProvider);
    final conversation = _conversation;
    final listing = conversation == null ? null : ref.watch(listingByIdProvider(conversation.propertyId)).valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(
        title: listing?.title(isAr) ?? context.t('navMessages'),
        titleWidget: conversation?.contact == null
            ? null
            : _ContactTitle(conversation: conversation!, myId: me.id, listing: listing?.title(isAr)),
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
                  Expanded(child: LiveRefresh(
                    every: const Duration(seconds: 3),
                    onCheck: _check,
                    onUnavailable: _unavailable,
                    child: _thread(context, me),
                  )),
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
                          tooltip: context.t('messageSend'),
                          // On the button, not the icon, so it greys out while sending.
                          color: AppColors.green,
                          onPressed: _sending ? null : _send,
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _thread(BuildContext context, AppUser me) {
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
        final mine = message.senderId == me.id;
        final contact = _conversation?.contact;
        // Newest first: the picture sits by the last message of each run.
        final endsRun = i == 0 || items[i - 1].senderId != message.senderId;
        final avatar = contact == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: 28,
                  child: endsRun
                      ? PersonAvatar(
                          id: message.senderId,
                          name: mine ? me.name : contact.name,
                          picture: mine ? me.picture : contact.picture,
                          radius: 14,
                        )
                      : null,
                ),
              );
        final bubble = Flexible(
          child: GestureDetector(
            onLongPress: mine ? null : () => reportConversation(context, widget.conversationId, messageId: message.id),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
              decoration: BoxDecoration(
                color: mine ? AppColors.green : AppColors.segmentBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                message.body,
                // Follows the message's own language, not the app's.
                textDirection: _startsArabic.hasMatch(message.body) ? TextDirection.rtl : TextDirection.ltr,
                style: context.type.body.copyWith(color: mine ? Colors.white : AppColors.textMain),
              ),
            ),
          ),
        );
        return Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine && avatar != null) ...[avatar, const SizedBox(width: 8)],
            bubble,
            if (mine && avatar != null) ...[const SizedBox(width: 8), avatar],
          ],
        );
      },
    );
  }
}

/// Who the chat is with, and about which home.
class _ContactTitle extends StatelessWidget {
  final Conversation conversation;
  final String myId;
  final String? listing;
  const _ContactTitle({required this.conversation, required this.myId, required this.listing});

  @override
  Widget build(BuildContext context) {
    final contact = conversation.contact!;
    return Row(
      children: [
        PersonAvatar(id: conversation.otherId(myId), name: contact.name, picture: contact.picture, radius: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contact.name,
                style: context.type.cardTitleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
              ),
              if (listing != null)
                Text(
                  listing!,
                  style: context.type.small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

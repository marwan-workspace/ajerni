import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/person_avatar.dart';
import '../../data/repositories/connected_messaging.dart';

/// Real conversations between tenants and owners about a listing — opened
/// from "Message owner" on listing details (handoff section 16). This is
/// what the Messages tab shows now instead of the old mock notifications
/// feed, which moved to the bell icon's inbox.
class ConnectedMessagesScreen extends ConsumerStatefulWidget {
  const ConnectedMessagesScreen({super.key});

  @override
  ConsumerState<ConnectedMessagesScreen> createState() => _ConnectedMessagesScreenState();
}

class _ConnectedMessagesScreenState extends ConsumerState<ConnectedMessagesScreen> {
  List<Conversation>? _items;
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
      final page = await ref
          .read(authControllerProvider.notifier)
          .authenticated((account) => MessagingRepository(account).list());
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _next = page.nextCursor;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed = error;
        _loading = false;
      });
    }
  }

  /// A new conversation goes on top; older pages already read stay.
  Future<void> _check() async {
    if (_items == null || _loading || _loadingMore) return;
    final page = await ref
        .read(authControllerProvider.notifier)
        .authenticated((account) => MessagingRepository(account).list());
    if (!mounted || _loading || _loadingMore) return;
    final updated = mergeLivePage(_items!, _next, page, (item) => item.id);
    setState(() {
      _items = updated.items;
      _next = updated.nextCursor;
    });
  }

  Future<void> _loadMore() async {
    final cursor = _next;
    if (cursor == null || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(authControllerProvider.notifier)
          .authenticated((account) => MessagingRepository(account).list(cursor: cursor));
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

  @override
  Widget build(BuildContext context) {
    final myId = ref.watch(authControllerProvider.select((user) => user.id));
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: context.t('navMessages')),
      body: SafeArea(child: LiveRefresh(
        onCheck: _check,
        onUnavailable: (error) => setState(() {
          _items = null;
          _failed = error;
        }),
        child: _body(context, myId),
      )),
    );
  }

  Widget _body(BuildContext context, String myId) {
    if (_loading) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(AppDimens.screenPadding),
        child: ListingListSkeleton(),
      );
    }
    if (_failed != null) {
      return ErrorState(message: context.t('conversationsLoadFailed'), onRetry: _load);
    }
    final items = _items ?? const [];
    if (items.isEmpty) {
      return EmptyState(icon: Icons.chat_bubble_outline, title: context.t('noConversations'));
    }
    final hasMore = _next != null;
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.green,
      backgroundColor: AppColors.card,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppDimens.screenPadding, 14, AppDimens.screenPadding, 140),
        itemCount: items.length + (hasMore ? 1 : 0),
        separatorBuilder: (context, i) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == items.length) {
            return Center(
              child: TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(context.t('loadMore')),
              ),
            );
          }
          final conversation = items[i];
          final amOwner = conversation.ownerId == myId;
          return _ConversationTile(
            conversation: conversation,
            personId: conversation.otherId(myId),
            roleLabel: context.t(amOwner ? 'conversationInquirer' : 'propertyOwner'),
            onTap: () => context.push('/conversation/${conversation.id}'),
          );
        },
      ),
    );
  }
}

class _ConversationTile extends ConsumerWidget {
  final Conversation conversation;
  final String personId;
  final String roleLabel;
  final VoidCallback onTap;
  const _ConversationTile({
    required this.conversation,
    required this.personId,
    required this.roleLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAr = ref.watch(localeControllerProvider).languageCode == 'ar';
    final listing = ref.watch(listingByIdProvider(conversation.propertyId)).valueOrNull;
    final home = listing?.title(isAr) ?? context.t('listingUnavailable');
    final contact = conversation.contact;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: AppColors.card,
        tintOpacity: 0.6,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            if (contact == null)
              const CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.segmentBg,
                child: Icon(Icons.chat_bubble_outline, color: AppColors.green),
              )
            else
              PersonAvatar(id: personId, name: contact.name, picture: contact.picture, radius: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact?.name ?? home,
                    style: context.type.cardTitleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  if (contact != null)
                    Text(home, style: context.type.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(roleLabel, style: context.type.small),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

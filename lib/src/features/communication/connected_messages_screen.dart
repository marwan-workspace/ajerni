import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/listing_skeleton.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_messages_repository.dart';
import '../../data/repositories/public_listings_repository.dart';
import '../auth/connected_account_screen.dart';
import '../listing/connected_listing_gallery.dart';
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(AppDimens.buttonHeight),
        backgroundColor: dark ? context.surfaces.raised : AppColors.segmentBg,
        foregroundColor: dark ? theme.colorScheme.onSurface : AppColors.green,
        shape: const StadiumBorder(),
      ),
      onPressed: _busy ? null : _open,
      child: Text(context.t('chatContactOwner')),
    );
  }
}

class ConnectedMessagesScreen extends ConsumerWidget {
  const ConnectedMessagesScreen({super.key, this.id});
  final String? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(connectedAccountProvider);
    final actor = account?.profile?.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = context.t(id == null ? 'chatMessages' : 'chatConversation');
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: dark ? AppBar(title: Text(title)) : GlassAppBar(title: title),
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
          : LayoutBuilder(
              builder: (context, constraints) => _Thread(
                key: ValueKey((account, id)),
                id: id!,
                actor: actor,
                maxComposerHeight: constraints.maxHeight * .48,
              ),
            ),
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            color: dark ? theme.colorScheme.primary : AppColors.green,
            backgroundColor: dark ? context.surfaces.card : AppColors.card,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenPadding,
                14,
                AppDimens.screenPadding,
                140,
              ),
              children: [
                for (final (index, thread) in _items.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ConversationTile(
                      thread: thread,
                      index: index,
                      actor: widget.actor,
                      onTap: () => context.push(_threadPath(thread.id)),
                    ),
                  ),
                if (_loading && _items.isEmpty)
                  const ConnectedCardListSkeleton()
                else if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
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
      ),
    );
  }
}

class _ConversationTile extends ConsumerWidget {
  const _ConversationTile({
    required this.thread,
    required this.index,
    required this.actor,
    required this.onTap,
  });
  final ListingConversation thread;
  final int index;
  final String actor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final type = theme.extension<AppTypography>()?.styles;
    final listing = ref.watch(publicListingProvider(thread.propertyId)).asData?.value;
    final roleLabel = context.t(
      thread.ownerId == actor ? 'chatWithInquirer' : 'chatWithOwner',
    );
    final headline = listing != null && listing.title.trim().isNotEmpty
        ? listing.title.trim()
        : roleLabel;
    final subtitleParts = <String>[
      if (listing != null && listing.title.trim().isNotEmpty) roleLabel,
      context.t('chatConversationNumber', {
        'number': MaterialLocalizations.of(context).formatDecimal(index + 1),
      }),
      if (thread.createdAt case final DateTime started)
        context.t('chatStarted', {
          'when': formatConnectedLocalTime(context, started),
        }),
    ];
    final photoId = listing?.coverPhotoId;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimens.cardRadiusLarge),
      child: GlassSurface(
        radius: AppDimens.cardRadiusLarge,
        tint: dark ? context.surfaces.card : AppColors.card,
        tintOpacity: dark ? .95 : .6,
        blurSigma: 16,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            if (photoId != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: ListingCover(
                    listingId: thread.propertyId,
                    photoId: photoId,
                  ),
                ),
              )
            else
              CircleAvatar(
                radius: 22,
                backgroundColor: dark
                    ? theme.colorScheme.primaryContainer
                    : AppColors.segmentBg,
                child: Icon(
                  Icons.chat_bubble_outline,
                  color: dark
                      ? theme.colorScheme.onPrimaryContainer
                      : AppColors.green,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dark
                        ? theme.textTheme.titleMedium
                        : type?.cardTitleMedium ?? theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: dark
                        ? theme.textTheme.bodySmall
                        : type?.small ?? theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const DirectionalIcon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _Thread extends ConsumerStatefulWidget {
  const _Thread({
    super.key,
    required this.id,
    required this.actor,
    required this.maxComposerHeight,
  });
  final double maxComposerHeight;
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
    // A malformed acknowledgement is an uncertain delivery. Only a local
    // validation failure or an explicit rejection can release the retry key.
    final MessageSubmission pending;
    try {
      pending = _pending ??= MessageSubmission(_composer.text);
    } on FormatException {
      setState(() => _sendError = 'chatInvalidMessage');
      return;
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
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
        if (error is ConnectedApiException &&
            error.status >= 400 &&
            error.status < 500 &&
            error.status != 408 &&
            error.status != 429) {
          _pending = null;
        }
        _sendError = switch (error) {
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

  Widget _messageInput(BuildContext context) {
    final compact = widget.maxComposerHeight < 180;
    final input = TextField(
      controller: _composer,
      enabled: !_sending && _pending == null,
      onChanged: (_) {
        if (_sendError != null && _pending == null) {
          setState(() => _sendError = null);
        }
      },
      maxLength: 4000,
      textInputAction: TextInputAction.send,
      onSubmitted: (_) => _send(),
      maxLines: compact ? 1 : 4,
      minLines: 1,
      decoration: InputDecoration(
        counterText: '',
        labelText: context.t('chatWrite'),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.inputRadiusLarge),
        ),
      ),
    );
    // Keep the field at the same element path while keyboard insets animate.
    return Row(
      children: [
        Expanded(child: input),
        const SizedBox(width: 10),
        _sendAction(
          context,
          compact:
              compact ||
              MediaQuery.sizeOf(context).width < 550 ||
              MediaQuery.textScalerOf(context).scale(14) > 18,
        ),
      ],
    );
  }

  Widget _sendAction(BuildContext context, {required bool compact}) {
    final send = _loading || _sending ? null : _send;
    final label = context.t(
      _pending == null || _sending ? 'chatSend' : 'chatRetry',
    );
    final icon = _sending
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(_pending == null ? Icons.send : Icons.refresh);
    if (compact) {
      return IconButton(
        tooltip: label,
        onPressed: send,
        icon: icon,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    return FilledButton.icon(onPressed: send, icon: icon, label: Text(label));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final largeText = MediaQuery.textScalerOf(context).scale(14) > 16;
            final wide = constraints.maxWidth >= 680 && !largeText;
            final showViewingLabel = constraints.maxWidth >= 320 && !largeText;
            Widget action(
              IconData icon,
              String key,
              VoidCallback? onPressed, {
              bool keepLabel = false,
            }) {
              final label = context.t(key);
              if (wide || keepLabel) {
                return TextButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon),
                  label: Text(label),
                );
              }
              return IconButton(
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                tooltip: label,
                onPressed: onPressed,
                icon: Icon(icon),
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (_accessible) ...[
                  action(
                    Icons.event_outlined,
                    'viewingsTitle',
                    () => context.push('${_threadPath(widget.id)}/viewings'),
                    keepLabel: showViewingLabel,
                  ),
                  action(
                    Icons.flag_outlined,
                    'conversationReportAccount',
                    () => openConversationReport(
                      context,
                      thread: widget.id,
                      actor: widget.actor,
                    ),
                  ),
                ],
                action(
                  Icons.refresh,
                  'chatRefresh',
                  _loading || _sending ? null : () => _load(reset: true),
                ),
              ],
            );
          },
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            reverse: true,
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenPadding,
              14,
              AppDimens.screenPadding,
              14,
            ),
            children: [
              for (final message in _items)
                _MessageBubble(
                  message: message,
                  mine: message.senderId == widget.actor,
                  report: () => openConversationReport(
                    context,
                    thread: widget.id,
                    actor: widget.actor,
                    message: message.id,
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
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxComposerHeight),
            child: SingleChildScrollView(
              child: _ComposerSurface(
                compact: widget.maxComposerHeight < 180,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _messageInput(context),
                    if (_sendError case final String key)
                      Semantics(
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            context.t(key),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _ComposerSurface extends StatelessWidget {
  const _ComposerSurface({required this.compact, required this.child});
  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Keep the same element path while keyboard insets animate so focus survives.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.all(compact ? 4 : AppDimens.actionBarMargin),
      child: GlassSurface(
        radius: AppDimens.actionBarRadius,
        tint: dark ? context.surfaces.card : AppColors.card,
        tintOpacity: dark ? .9 : .72,
        blurSigma: 26,
        padding: EdgeInsets.all(compact ? 4 : 16),
        child: child,
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.mine,
    required this.report,
  });
  final ListingMessage message;
  final bool mine;
  final VoidCallback report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final foreground = mine
        ? Colors.white
        : dark
        ? scheme.onSurface
        : AppColors.textMain;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .72,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: mine
              ? AppColors.green
              : dark
              ? context.surfaces.card
              : AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: mine
              ? null
              : Border.all(color: context.surfaces.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t(mine ? 'chatYou' : 'chatOtherParty'),
              style: theme.textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              message.body,
              style:
                  (theme.extension<AppTypography>()?.styles.body ??
                          theme.textTheme.bodyLarge)
                      ?.copyWith(color: foreground),
            ),
            const SizedBox(height: 6),
            Text(
              formatConnectedLocalTime(context, message.createdAt),
              style: theme.textTheme.labelSmall?.copyWith(color: foreground),
            ),
            if (!mine)
              TextButton(
                onPressed: report,
                child: Text(context.t('conversationReportMessage')),
              ),
          ],
        ),
      ),
    );
  }
}

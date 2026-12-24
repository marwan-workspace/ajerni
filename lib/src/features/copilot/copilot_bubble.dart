import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../auth/connected_account_screen.dart';

const _copilotIcon = Icons.auto_awesome;

/// Whether the floating bubble is shown. Dragging it onto the trash hides it;
/// the full-screen copilot (Profile) can bring it back.
final copilotBubbleVisibleProvider = StateProvider<bool>((ref) => true);

const _bubbleSize = 56.0;
const _trashSize = 68.0;

/// The draggable copilot bubble and its trash target, laid over the tab shell.
class CopilotBubbleLayer extends ConsumerStatefulWidget {
  const CopilotBubbleLayer({
    super.key,
    this.onOpen,
    this.actor,
    this.bottomInset = 12,
  });
  final VoidCallback? onOpen;
  final String? actor;
  final double bottomInset;

  @override
  ConsumerState<CopilotBubbleLayer> createState() => _CopilotBubbleLayerState();
}

class _CopilotBubbleLayerState extends ConsumerState<CopilotBubbleLayer> {
  Offset? _pos;
  bool _dragging = false;

  // The connected Scaffold already lays its body above the bottom bar;
  // add extra bottomInset so the bubble clears floating FABs and action bars.
  double get _navInset => widget.actor == null
      ? AppDimens.navBottomOffset + AppDimens.navHeight + widget.bottomInset
      : widget.bottomInset;

  Offset _trashCenter(Size area) => Offset(
    area.width / 2,
    area.height -
        _navInset -
        20 -
        _trashSize / 2,
  );

  bool _overTrash(Size area) {
    final bubble =
        (_pos ?? Offset.zero) + const Offset(_bubbleSize / 2, _bubbleSize / 2);
    return (bubble - _trashCenter(area)).distance < _trashSize * 0.8;
  }

  void _open() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: dark ? context.surfaces.card : AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CopilotSheet(actor: widget.actor),
    );
  }

  void _drop(Size area) {
    final hide = _overTrash(area);
    setState(() {
      _dragging = false;
      if (hide) _pos = null;
    });
    if (!hide) {
      // Snap cleanly to the nearest horizontal edge so content stays readable.
      final current = _pos;
      if (current != null) {
        final snapRight = (current.dx + _bubbleSize / 2) >= area.width / 2;
        final snappedX = snapRight
            ? area.width - AppDimens.navMargin - _bubbleSize
            : AppDimens.navMargin;
        setState(() => _pos = Offset(snappedX, current.dy));
      }
      return;
    }
    ref.read(copilotBubbleVisibleProvider.notifier).state = false;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(context.t('copilotHidden')),
          action: SnackBarAction(
            label: context.t('copilotUndo'),
            onPressed: () =>
                ref.read(copilotBubbleVisibleProvider.notifier).state = true,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final visible = ref.watch(copilotBubbleVisibleProvider);
    if (!visible) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final bottomLimit =
            area.height -
            _navInset -
            10 -
            _bubbleSize;
        if (bottomLimit < 40 || area.width < _bubbleSize) {
          return const SizedBox.shrink();
        }
        // Default to the bottom-trailing corner so leading titles, prices,
        // locations, and menu icons are never obscured in LTR or RTL.
        final home = Offset(
          rtl
              ? AppDimens.navMargin
              : area.width - AppDimens.navMargin - _bubbleSize,
          bottomLimit - 4,
        );
        Offset clampPos(Offset o) => Offset(
          o.dx.clamp(0, area.width - _bubbleSize),
          o.dy.clamp(40, bottomLimit),
        );
        final pos = clampPos(_pos ?? home);
        final trashHot = _dragging && _overTrash(area);
        final trash = _trashCenter(area);
        return Stack(
          children: [
            if (_dragging)
              Positioned(
                left: trash.dx - _trashSize / 2,
                top: trash.dy - _trashSize / 2,
                child: AnimatedScale(
                  scale: trashHot ? 1.25 : 1,
                  duration: const Duration(milliseconds: 120),
                  child: Container(
                    width: _trashSize,
                    height: _trashSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: trashHot ? AppColors.error : Colors.black54,
                    ),
                    child: const Icon(
                      Icons.delete_outline,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
            Positioned(
              left: pos.dx,
              top: pos.dy,
              child: Semantics(
                button: true,
                label: context.t('copilotOpen'),
                child: GestureDetector(
                  onTap: widget.onOpen ?? _open,
                  onPanStart: (_) => setState(() {
                    _pos = pos;
                    _dragging = true;
                  }),
                  onPanUpdate: (d) =>
                      setState(() => _pos = clampPos((_pos ?? pos) + d.delta)),
                  onPanEnd: (_) => _drop(area),
                  onPanCancel: () => setState(() => _dragging = false),
                  child: AnimatedScale(
                    scale: _dragging ? 1.12 : 1,
                    duration: const Duration(milliseconds: 120),
                    child: Material(
                      color: AppColors.green,
                      shape: const CircleBorder(),
                      elevation: _dragging ? 12 : 6,
                      shadowColor: Colors.black45,
                      child: const SizedBox(
                        width: _bubbleSize,
                        height: _bubbleSize,
                        child: Icon(
                          _copilotIcon,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Full-screen conversational copilot, reached from Profile or expanded from
/// the floating sheet. Enforces actor isolation when [actor] is provided.
class CopilotScreen extends ConsumerWidget {
  const CopilotScreen({super.key, this.actor});
  final String? actor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bubbleShown = ref.watch(copilotBubbleVisibleProvider);
    final currentActor = ref.watch(connectedAccountProvider)?.profile?.id;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    final bg = dark ? context.surfaces.page : AppColors.card;
    if (actor != null && currentActor != actor) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(title: Text(context.t('rentalLawTitle'))),
        body: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: dark ? colors.surface : AppColors.card,
        surfaceTintColor: Colors.transparent,
        title: Text(
          context.t('rentalLawTitle'),
          style: context.type.sectionHeading,
          maxLines: 2,
        ),
        actions: [
          if (!bubbleShown)
            TextButton.icon(
              onPressed: () {
                ref.read(copilotBubbleVisibleProvider.notifier).state = true;
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(
                    SnackBar(content: Text(context.t('copilotBubbleBack'))),
                  );
              },
              icon: Icon(_copilotIcon, color: accent, size: 20),
              label: Text(
                context.t('copilotShowBubble'),
                style: context.type.chip.copyWith(color: accent),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: CopilotChat(key: ValueKey(actor ?? 'fixture'), actor: actor),
      ),
    );
  }
}

typedef _Source = ({String summary, String reference, Uri url});

final _arabic = RegExp(r'[ء-ي]');

class _Msg {
  _Msg.user(this.text)
    : fromUser = true,
      notice = null,
      sources = const [],
      error = false,
      refusal = false,
      needsContext = false,
      direction = null;
  _Msg.bot(
    this.text, {
    this.notice,
    this.sources = const [],
    this.error = false,
    this.refusal = false,
    this.needsContext = false,
    this.direction,
  }) : fromUser = false;
  final bool fromUser;
  final String text;
  final String? notice;
  final List<_Source> sources;
  final bool error;
  final bool refusal;
  final bool needsContext;
  final TextDirection? direction;
}

class _CopilotSheet extends ConsumerWidget {
  const _CopilotSheet({this.actor});
  final String? actor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentActor = ref.watch(connectedAccountProvider)?.profile?.id;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    if (actor != null && currentActor != actor) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenPadding,
                14,
                8,
                6,
              ),
              child: Row(
                children: [
                  Icon(
                    _copilotIcon,
                    color: dark ? colors.primary : AppColors.green,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.t('rentalLawTitle'),
                      style: context.type.sectionHeading,
                    ),
                  ),
                  if (actor != null)
                    IconButton(
                      tooltip: context.t('rentalLawTitle'),
                      icon: const Icon(Icons.open_in_full, size: 20),
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/browse/account/copilot');
                      },
                    ),
                  IconButton(
                    tooltip: context.t('copilotClose'),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: dark ? context.surfaces.borderSubtle : AppColors.border,
            ),
            Expanded(
              child: CopilotChat(
                key: ValueKey(('sheet', actor ?? 'fixture')),
                actor: actor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The conversation itself: messages, sample questions and the input row.
class CopilotChat extends ConsumerStatefulWidget {
  const CopilotChat({super.key, this.actor});
  final String? actor;

  @override
  ConsumerState<CopilotChat> createState() => _CopilotChatState();
}

class _CopilotChatState extends ConsumerState<CopilotChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  bool _busy = false;

  bool get _sameActor =>
      widget.actor == null ||
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Only the two official domains over plain https are shown as sources.
  _Source _source(Object? value) {
    final map = value as Map<String, dynamic>;
    final uri = Uri.parse(map['url'] as String);
    final isForm =
        uri.host == 'ammancity.gov.jo' &&
        uri.path == '/ar/eservices/app_rnt1.aspx' &&
        !uri.hasFragment;
    final isDocument =
        uri.path.endsWith('.pdf') &&
        RegExp(r'^page=[1-9]\d*$').hasMatch(uri.fragment);
    if (uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        uri.hasQuery ||
        !(isForm || isDocument) ||
        (map['summary'] as String).trim().isEmpty ||
        (map['reference'] as String).trim().isEmpty ||
        !const {'www.mol.gov.jo', 'ammancity.gov.jo'}.contains(uri.host)) {
      throw const FormatException();
    }
    return (
      summary: map['summary'] as String,
      reference: map['reference'] as String,
      url: uri,
    );
  }

  Future<void> _ask([String? preset]) async {
    final question = (preset ?? _input.text).trim();
    if (question.isEmpty || _busy || !_sameActor) return;
    FocusScope.of(context).unfocus();
    _input.clear();
    setState(() {
      _messages.add(_Msg.user(question));
      _busy = true;
    });
    _scrollDown();

    final hasConnected =
        widget.actor != null ||
        ref.read(authControllerProvider.notifier).isConnected;
    _Msg reply;
    if (!hasConnected) {
      reply = _Msg.bot(context.t('needsConnection'), error: true);
    } else {
      final language = _arabic.hasMatch(question) ? 'ar' : 'en';
      final direction = language == 'ar'
          ? TextDirection.rtl
          : TextDirection.ltr;
      try {
        final data = await ref
            .read(connectedAccountProvider.notifier)
            .runAuthenticated(() async {
              final account = ref.read(connectedAccountRepositoryProvider);
              return readApiObject(
                await account.sendAuthenticated(
                  'POST',
                  ['legal-copilot', 'ask'],
                  body: {'language': language, 'question': question},
                ),
              );
            });
        if (!mounted || !_sameActor) return;
        if (data['status'] == 'unsupported') {
          final needsContext = data['needsContext'] == true;
          reply = _Msg.bot(
            context.t(needsContext ? 'rentalLawContext' : 'rentalLawRefuse'),
            refusal: true,
            needsContext: needsContext,
          );
        } else {
          final refs = (data['sources'] as List).map(_source).toList();
          final notice = (data['notice'] as String).trim();
          if (data['status'] != 'matched' ||
              refs.isEmpty ||
              refs.length > 2 ||
              notice.isEmpty) {
            throw const FormatException();
          }
          final label = switch (data['mode']) {
            'gemini-ranked' => 'rentalLawRanked',
            'local' => 'rentalLawLocal',
            _ => throw const FormatException(),
          };
          reply = _Msg.bot(
            context.t(label),
            notice: notice,
            sources: refs,
            direction: direction,
          );
        }
      } catch (_) {
        if (!mounted || !_sameActor) return;
        reply = _Msg.bot(context.t('rentalLawError'), error: true);
      }
    }
    if (!mounted || !_sameActor) return;
    setState(() {
      _messages.add(reply);
      _busy = false;
    });
    _scrollDown();
  }

  Widget _botBubble(_Msg m) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final bubbleBg = dark ? context.surfaces.raised : AppColors.surfaceMuted;
    final cardBg = dark ? context.surfaces.card : AppColors.card;
    final cardBorder = dark ? context.surfaces.borderSubtle : AppColors.border;
    final accent = dark ? colors.primary : AppColors.green;
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10, end: 40),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: m.refusal
            ? colors.secondaryContainer.withValues(alpha: dark ? 0.35 : 0.45)
            : bubbleBg,
        borderRadius: BorderRadius.circular(18),
        border: m.refusal
            ? Border.all(color: colors.outlineVariant)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.refusal)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 17,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.t(
                        m.needsContext
                            ? 'copilotContextTitle'
                            : 'copilotRefusalTitle',
                      ),
                      style: context.type.chip.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Text(
            m.text,
            style: context.type.body.copyWith(
              color: m.error ? colors.error : null,
              fontWeight: m.sources.isEmpty ? null : FontWeight.w600,
            ),
          ),
          if (m.notice != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                m.notice!,
                textDirection: m.direction,
                style: context.type.small,
              ),
            ),
          for (final s in m.sources)
            Container(
              key: ValueKey((s.reference, s.url)),
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cardBorder),
              ),
              child: Directionality(
                textDirection: m.direction ?? Directionality.of(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.menu_book_outlined, size: 15, color: accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            context.t('copilotOfficialSourceBadge'),
                            style: context.type.small.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText(s.summary, style: context.type.body),
                    const SizedBox(height: 8),
                    Text(
                      s.reference,
                      style: context.type.chip.copyWith(color: accent),
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      title: Text(
                        context.t('rentalLawLink'),
                        style: context.type.chip,
                      ),
                      subtitle: Text(
                        s.url.host,
                        textDirection: TextDirection.ltr,
                        style: context.type.small,
                      ),
                      children: [
                        SelectableText(
                          s.url.toString(),
                          textDirection: TextDirection.ltr,
                          style: context.type.small,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: s.url.toString()),
                              );
                              ScaffoldMessenger.of(context)
                                ..clearSnackBars()
                                ..showSnackBar(
                                  SnackBar(content: Text(context.t('copied'))),
                                );
                            },
                            icon: const Icon(Icons.copy_outlined, size: 16),
                            label: Text(context.t('copilotCopyLink')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _userBubble(_Msg m) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsetsDirectional.only(bottom: 10, start: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: dark ? colors.primary : AppColors.green,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          m.text,
          style: context.type.body.copyWith(
            color: dark ? colors.onPrimary : Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final accent = dark ? colors.primary : AppColors.green;
    final samples = const [
      'rentalLawRepairs',
      'rentalLawSublet',
      'rentalLawAnnex',
      'copilotFollowUpNotice',
      'copilotFollowUpDeposit',
    ];
    final askedTexts = {
      for (final m in _messages)
        if (m.fromUser) m.text.trim(),
    };
    final followUps = [
      for (final key in samples)
        if (!askedTexts.contains(context.t(key))) key,
    ].take(3).toList();
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(AppDimens.screenPadding),
            children: [
              _botBubble(_Msg.bot(context.t('copilotWelcome'))),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${context.t('rentalLawScope')}\n\n${context.t('rentalLawPrivacy')}',
                  style: context.type.small,
                ),
              ),
              for (final m in _messages)
                m.fromUser ? _userBubble(m) : _botBubble(m),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        context.t('copilotThinking'),
                        style: context.type.small,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (!_busy && followUps.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_messages.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenPadding,
                    4,
                    AppDimens.screenPadding,
                    4,
                  ),
                  child: Text(
                    context.t('copilotFollowUpLabel'),
                    style: context.type.small,
                  ),
                ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.screenPadding,
                  ),
                  children: [
                    for (final key in followUps)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ActionChip(
                          label: Text(context.t(key), style: context.type.chip),
                          backgroundColor: dark
                              ? context.surfaces.raised
                              : AppColors.surfaceMuted,
                          side: BorderSide.none,
                          onPressed: () => _ask(context.t(key)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimens.screenPadding,
            10,
            12,
            14,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: !_busy,
                  maxLength: 240,
                  minLines: 1,
                  maxLines: 3,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _ask(),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: context.t('rentalLawAsk'),
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: context.t('copilotSend'),
                style: IconButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: dark ? colors.onPrimary : Colors.white,
                ),
                onPressed: _busy || _input.text.trim().isEmpty ? null : _ask,
                icon: const DirectionalIcon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import '../copilot/copilot_bubble.dart';
import 'connected_account_screen.dart';

class RentalLawScreen extends ConsumerWidget {
  const RentalLawScreen({super.key, required this.actor});
  final String actor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != actor) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    return _Session(key: ValueKey(actor), actor: actor);
  }
}

class _Session extends ConsumerStatefulWidget {
  const _Session({required super.key, required this.actor});
  final String actor;
  @override
  ConsumerState<_Session> createState() => _SessionState();
}

typedef _Source = ({String summary, String reference, Uri url});

final _arabic = RegExp(r'[\u0621-\u064a]');

class _SessionState extends ConsumerState<_Session> {
  final _question = TextEditingController();
  bool _busy = false;
  TextDirection? _answerDirection;
  final _feedback = GlobalKey();
  String? _message;
  String? _notice;
  List<_Source> _sources = const [];

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _clear() {
    _answerDirection = null;
    _message = null;
    _notice = null;
    _sources = const [];
  }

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

  Future<void> _ask() async {
    final question = _question.text.trim();
    if (question.isEmpty ||
        _busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _clear();
    });
    final language = _arabic.hasMatch(question) ? 'ar' : 'en';
    try {
      final data = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () async => readApiObject(
              await ref
                  .read(connectedAccountRepositoryProvider)
                  .sendAuthenticated(
                    'POST',
                    ['legal-copilot', 'ask'],
                    body: {'language': language, 'question': question},
                  ),
            ),
          );
      if (!mounted ||
          ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
        return;
      }
      if (data['status'] == 'unsupported') {
        _message = data['needsContext'] == true
            ? 'rentalLawContext'
            : 'rentalLawRefuse';
        return;
      }
      final refs = (data['sources'] as List).map(_source).toList();
      if (data['status'] != 'matched' || refs.isEmpty || refs.length > 2) {
        throw const FormatException();
      }
      _notice = (data['notice'] as String).trim();
      if (_notice!.isEmpty) throw const FormatException();
      _answerDirection = language == 'ar'
          ? TextDirection.rtl
          : TextDirection.ltr;
      _message = switch (data['mode']) {
        'gemini-ranked' => 'rentalLawRanked',
        'local' => 'rentalLawLocal',
        _ => throw const FormatException(),
      };
      _sources = refs;
    } catch (_) {
      _clear();
      _message = 'rentalLawError';
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final target = _feedback.currentContext;
          if (target == null || _message == null) return;
          Scrollable.ensureVisible(
            target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final failed = _message == 'rentalLawError';
    final bubbleShown = ref.watch(copilotBubbleVisibleProvider);
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: AppBar(
        backgroundColor: (dark ? colors.surface : AppColors.card).withValues(
          alpha: dark ? 0.94 : 0.92,
        ),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(context.t('rentalLawTitle'), maxLines: 2),
        toolbarHeight: MediaQuery.textScalerOf(context).scale(20) > 28
            ? 112
            : null,
        actions: [
          if (!bubbleShown)
            IconButton(
              tooltip: context.t('copilotShowBubble'),
              icon: const Icon(Icons.auto_awesome),
              onPressed: () {
                ref.read(copilotBubbleVisibleProvider.notifier).state = true;
              },
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t('rentalLawScope')),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.lock_outline,
                                size: 18,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.t('rentalLawPrivacy'),
                                  style: style.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _question,
                    enabled: !_busy,
                    enableSuggestions: false,
                    autocorrect: false,
                    textDirection: _question.text.isEmpty
                        ? null
                        : _arabic.hasMatch(_question.text)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    maxLength: 240,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: context.t('rentalLawAsk'),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(_clear),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _busy || _question.text.trim().isEmpty
                        ? null
                        : _ask,
                    child: Text(
                      context.t(failed ? 'retry' : 'rentalLawSearch'),
                    ),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  if (_message case final key?)
                    Semantics(
                      key: _feedback,
                      liveRegion: true,
                      child: Text(
                        context.t(key),
                        style: style.titleSmall?.copyWith(
                          color: failed ? colors.error : colors.primary,
                        ),
                      ),
                    ),
                  if (_notice case final notice?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        notice,
                        textDirection: _answerDirection,
                        style: style.bodySmall,
                      ),
                    ),
                  for (final source in _sources)
                    Card(
                      key: ValueKey((source.reference, source.url)),
                      elevation: 0,
                      color: colors.surface,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.outlineVariant),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Directionality(
                              textDirection: _answerDirection!,
                              child: SelectableText(
                                source.summary,
                                style: style.bodyLarge,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              source.reference,
                              textDirection: _answerDirection,
                              style: style.labelLarge?.copyWith(
                                color: colors.primary,
                              ),
                            ),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: Text(
                                context.t('rentalLawLink'),
                                style: style.titleSmall,
                              ),
                              subtitle: Text(
                                source.url.host,
                                textDirection: TextDirection.ltr,
                                style: style.bodySmall,
                              ),
                              children: [
                                SelectableText(
                                  source.url.toString(),
                                  textDirection: TextDirection.ltr,
                                  style: style.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!_busy && _sources.isEmpty)
                    for (final key in const [
                      'rentalLawRepairs',
                      'rentalLawSublet',
                      'rentalLawAnnex',
                    ])
                      TextButton(
                        onPressed: () => setState(() {
                          _clear();
                          _question.text = context.t(key);
                        }),
                        child: Text(context.t(key)),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

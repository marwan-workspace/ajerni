import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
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

typedef _Source = ({String summary, String reference, String url});

class _SessionState extends ConsumerState<_Session> {
  final _question = TextEditingController();
  bool _busy = false;
  String? _message;
  String? _notice;
  List<_Source> _sources = const [];

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _clear() {
    _message = null;
    _notice = null;
    _sources = const [];
  }

  _Source _source(Object? value) {
    final map = value as Map<String, dynamic>;
    final uri = Uri.parse(map['url'] as String);
    if (uri.scheme != 'https' ||
        !const {'www.mol.gov.jo', 'ammancity.gov.jo'}.contains(uri.host)) {
      throw const FormatException();
    }
    return (
      summary: map['summary'] as String,
      reference: map['reference'] as String,
      url: uri.toString(),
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
    final language = RegExp(r'[\u0621-\u064a]').hasMatch(question)
        ? 'ar'
        : 'en';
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
        _message = 'rentalLawRefuse';
        return;
      }
      final refs = (data['sources'] as List).map(_source).toList();
      if (data['status'] != 'matched' || refs.isEmpty || refs.length > 2) {
        throw const FormatException();
      }
      _notice = data['notice'] as String;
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('rentalLawTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.t('rentalLawScope')),
          const SizedBox(height: 10),
          Text(context.t('rentalLawPrivacy'), style: style.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _question,
            enabled: !_busy,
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
            onPressed: _busy || _question.text.trim().isEmpty ? null : _ask,
            child: Text(context.t('rentalLawSearch')),
          ),
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          if (_message case final key?)
            Semantics(
              liveRegion: true,
              child: Text(context.t(key), style: style.titleSmall),
            ),
          if (_notice case final notice?) Text(notice, style: style.bodySmall),
          for (final source in _sources)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(source.summary, style: style.bodyLarge),
                    const SizedBox(height: 10),
                    Text(source.reference, style: style.labelLarge),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(context.t('rentalLawLink')),
                      children: [
                        SelectableText(
                          source.url,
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
    );
  }
}

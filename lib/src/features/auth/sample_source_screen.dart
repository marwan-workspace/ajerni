import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import 'connected_account_screen.dart';

bool isSampleSource(String api) {
  final uri = Uri.tryParse(api);
  return uri?.scheme == 'http' &&
      const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri?.host);
}

class SimulatedSourceScreen extends ConsumerWidget {
  const SimulatedSourceScreen({super.key, required this.actorId});
  final String actorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != actorId) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    return _SourceSession(key: ValueKey(actorId), actorId: actorId);
  }
}

class _SourceSession extends ConsumerStatefulWidget {
  const _SourceSession({super.key, required this.actorId});
  final String actorId;

  @override
  ConsumerState<_SourceSession> createState() => _SimulatedSourceScreenState();
}

class _SimulatedSourceScreenState extends ConsumerState<_SourceSession> {
  final _question = TextEditingController();
  bool _busy = false;
  String? _message;
  ({String excerpt, String reference})? _citation;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  void _clear() {
    _message = null;
    _citation = null;
  }

  Future<void> _lookup() async {
    final question = _question.text.trim();
    if (question.isEmpty ||
        _busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
      return;
    }
    setState(() {
      _busy = true;
      _clear();
    });
    final language = RegExp(r'[\u0621-\u064a]').hasMatch(question)
        ? 'ar'
        : 'en';
    try {
      final response = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () async => readApiObject(
              await ref
                  .read(connectedAccountRepositoryProvider)
                  .sendAuthenticated(
                    'POST',
                    ['sample-copilot', 'lookup'],
                    body: {'language': language, 'question': question},
                  ),
            ),
          );
      if (!mounted ||
          ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
        return;
      }
      if (response['synthetic'] != true) throw const FormatException();
      if (response['status'] == 'insufficient_evidence') {
        _message = 'simulatedSourceMissing';
        return;
      }
      final source = response['source'] as Map<String, dynamic>;
      if (response['status'] != 'matched' ||
          source['sourceId'] != 'fictional-demo-handbook') {
        throw const FormatException();
      }
      _citation = (
        excerpt: source['excerpt'] as String,
        reference: "${source['section']} · ${source['version']}",
      );
    } catch (_) {
      _message = 'simulatedSourceError';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sample = context.t('simulatedSourceSample');
    return Scaffold(
      appBar: AppBar(title: Text(context.t('simulatedSourceTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(context.t('simulatedSourceDisclosure')),
          const SizedBox(height: 16),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _clear();
                    _question.text = sample;
                  }),
            child: Text(sample),
          ),
          TextField(
            controller: _question,
            enabled: !_busy,
            maxLength: 240,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.t('simulatedSourceQuestion'),
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_clear),
          ),
          FilledButton(
            onPressed: _busy || _question.text.trim().isEmpty ? null : _lookup,
            child: Text(context.t('simulatedSourceSearch')),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message case final key?)
            Semantics(liveRegion: true, child: Text(context.t(key))),
          if (_citation case final source?)
            Card(
              child: ListTile(
                title: Text(source.excerpt),
                subtitle: Text(
                  "${context.t('simulatedSourceRef')} ${source.reference}",
                ),
              ),
            ),
        ],
      ),
    );
  }
}

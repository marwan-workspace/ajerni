import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import 'connected_account_screen.dart';

const simulatedOwnershipEnabled =
    kDebugMode && bool.fromEnvironment('AJERNI_DEMO_OWNERSHIP');

enum _VerificationMode { identity, ownership, ownershipQueue }

class SimulatedVerificationScreen extends ConsumerWidget {
  const SimulatedVerificationScreen.identity({super.key, required this.actor})
    : _mode = _VerificationMode.identity,
      listingId = null;

  const SimulatedVerificationScreen.ownership({
    super.key,
    required this.actor,
    required String this.listingId,
  }) : _mode = _VerificationMode.ownership;

  const SimulatedVerificationScreen.ownershipQueue({
    super.key,
    required this.actor,
  }) : _mode = _VerificationMode.ownershipQueue,
       listingId = null;

  final String actor;
  final _VerificationMode _mode;
  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != actor) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.t('contractSignIn'))),
      );
    }
    return _VerificationSession(
      key: ValueKey((actor, _mode, listingId)),
      actor: actor,
      mode: _mode,
      listingId: listingId,
    );
  }
}

class _VerificationSession extends ConsumerStatefulWidget {
  const _VerificationSession({
    super.key,
    required this.actor,
    required this.mode,
    required this.listingId,
  });
  final String actor;
  final _VerificationMode mode;
  final String? listingId;

  @override
  ConsumerState<_VerificationSession> createState() =>
      _SimulatedVerificationScreenState();
}

class _SimulatedVerificationScreenState
    extends ConsumerState<_VerificationSession> {
  Map<String, dynamic>? _request;
  List<Map<String, dynamic>> _queue = [];
  bool _canReview = false;
  bool _busy = false;
  bool _failed = false;
  String _scenario = 'sample_match';

  bool get _reviewOnly => widget.mode == _VerificationMode.ownershipQueue;
  String get _resource => widget.mode == _VerificationMode.identity
      ? 'identity-checks'
      : 'ownership-checks';
  List<String> get _applicationPath => switch (widget.listingId) {
    final String id => ['listings', id],
    null => ['me'],
  };

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh({
    String? scenario,
    String? reviewId,
    String? decision,
  }) async {
    if (_busy || !_sameActor) return;
    setState(() {
      _busy = true;
      _failed = false;
      // A failed refresh must not leave the previous actor or listing's
      // evidence visible alongside an access or availability error.
      _request = null;
      _canReview = false;
      _queue = [];
    });
    try {
      final account = ref.read(connectedAccountProvider.notifier);
      final repository = ref.read(connectedAccountRepositoryProvider);
      Future<Map<String, dynamic>> request(
        String method,
        List<String> parts, [
        Map<String, Object?>? body,
      ]) => account.runAuthenticated(
        () async => readApiObject(
          await repository.sendAuthenticated(method, [
            _resource,
            ...parts,
          ], body: body),
        ),
      );

      if (scenario != null) {
        await request('POST', _applicationPath, {'scenario': scenario});
      }
      if (reviewId != null && decision != null) {
        await request('PUT', ['reviews', reviewId], {'decision': decision});
      }
      if (!mounted || !_sameActor) return;
      final status = _reviewOnly
          ? null
          : await request('GET', _applicationPath);
      if (!mounted || !_sameActor) return;
      final reviewer = _reviewOnly || status?['canReview'] == true;
      final queue = reviewer ? await request('GET', ['reviews']) : null;
      if (!mounted || !_sameActor) return;
      setState(() {
        _canReview = reviewer;
        _request = status?['request'] as Map<String, dynamic>?;
        _queue = (queue?['items'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
      });
    } on Exception {
      if (mounted && _sameActor) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final own = _request;
    final (title, details) = switch (widget.mode) {
      _VerificationMode.identity => (
        'simulatedIdentityTitle',
        'simulatedIdentityDetails',
      ),
      _VerificationMode.ownership => (
        'simulatedOwnershipTitle',
        'simulatedOwnershipDetails',
      ),
      _VerificationMode.ownershipQueue => (
        'simulatedOwnershipQueue',
        'simulatedOwnershipQueueDetails',
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.t(title))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(context.t(details)),
          if (_busy) const LinearProgressIndicator(),
          if (_failed) Text(context.t('simulatedIdentityLoadFailed')),
          if (own != null) ...[
            ListTile(
              title: Text(context.t('simulatedIdentity_${own['status']}')),
              subtitle: Text(context.t('simulatedIdentity_${own['scenario']}')),
            ),
          ] else if (!_reviewOnly && !_busy && !_failed) ...[
            DropdownButton<String>(
              value: _scenario,
              isExpanded: true,
              items: [
                for (final scenario in ['sample_match', 'sample_incomplete'])
                  DropdownMenuItem(
                    value: scenario,
                    child: Text(context.t('simulatedIdentity_$scenario')),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _scenario = value);
              },
            ),
            FilledButton(
              onPressed: () => _refresh(scenario: _scenario),
              child: Text(context.t('simulatedIdentitySubmit')),
            ),
          ],
          if (_canReview && !_failed) ...[
            if (!_reviewOnly) ...[
              const Divider(),
              Text(
                context.t('simulatedIdentityQueue'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
            if (_queue.isEmpty && !_busy) Text(context.t('simulatedIdentityEmpty')),
            for (final item in _queue)
              Card(
                child: ListTile(
                  title: Text(context.t('simulatedIdentity_${item['scenario']}')),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((item['id'] as String).substring(0, 8)),
                      if (item['listingId'] case final String listing)
                        Text(
                          context.t('simulatedOwnershipListing', {
                            'reference': listing.split('-').first,
                          }),
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (item['scenario'] == 'sample_match')
                            FilledButton(
                              onPressed: _busy
                                  ? null
                                  : () => _refresh(
                                      reviewId: item['id'] as String,
                                      decision: 'demo_approved',
                                    ),
                              child: Text(context.t('simulatedIdentityApprove')),
                            ),
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _refresh(
                                    reviewId: item['id'] as String,
                                    decision: 'demo_declined',
                                  ),
                            child: Text(context.t('simulatedIdentityDecline')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
          TextButton(
            onPressed: _busy ? null : _refresh,
            child: Text(
              context.t(
                _reviewOnly ? 'reviewRefreshQueue' : 'reviewRefreshStatus',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_account_repository.dart';
import '../../data/repositories/connected_api.dart';
import 'connected_account_screen.dart';

const demoOwnershipEnabled =
    kDebugMode && bool.fromEnvironment('AJERNI_DEMO_OWNERSHIP');

enum _VerificationMode { identity, ownership, ownershipQueue }

class SimulatedVerificationScreen extends ConsumerStatefulWidget {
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
  ConsumerState<SimulatedVerificationScreen> createState() =>
      _SimulatedVerificationScreenState();
}

class _SimulatedVerificationScreenState
    extends ConsumerState<SimulatedVerificationScreen> {
  Map<String, dynamic>? _request;
  List<Map<String, dynamic>> _queue = [];
  bool _canReview = false;
  bool _busy = false;
  bool _failed = false;
  String _scenario = 'sample_match';

  bool get _reviewOnly => widget._mode == _VerificationMode.ownershipQueue;
  String get _resource => widget._mode == _VerificationMode.identity
      ? 'demo-identity'
      : 'demo-ownership';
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
    final sameActor =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final own = _request;
    final (title, details) = switch (widget._mode) {
      _VerificationMode.identity => (
        'demoIdentityTitle',
        'demoIdentityDetails',
      ),
      _VerificationMode.ownership => (
        'demoOwnershipTitle',
        'demoOwnershipDetails',
      ),
      _VerificationMode.ownershipQueue => (
        'demoOwnershipQueue',
        'demoOwnershipQueueDetails',
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.t(title))),
      body: sameActor
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(context.t(details)),
                if (_busy) const LinearProgressIndicator(),
                if (_failed) Text(context.t('demoIdentityLoadFailed')),
                if (own != null) ...[
                  ListTile(
                    title: Text(context.t('demoIdentity_${own['status']}')),
                    subtitle: Text(
                      context.t('demoIdentity_${own['scenario']}'),
                    ),
                  ),
                ] else if (!_reviewOnly && !_busy && !_failed) ...[
                  DropdownButton<String>(
                    value: _scenario,
                    isExpanded: true,
                    items: [
                      for (final scenario in [
                        'sample_match',
                        'sample_incomplete',
                      ])
                        DropdownMenuItem(
                          value: scenario,
                          child: Text(context.t('demoIdentity_$scenario')),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _scenario = value);
                    },
                  ),
                  FilledButton(
                    onPressed: () => _refresh(scenario: _scenario),
                    child: Text(context.t('demoIdentitySubmit')),
                  ),
                ],
                if (_canReview && !_failed) ...[
                  if (!_reviewOnly) ...[
                    const Divider(),
                    Text(
                      context.t('demoIdentityQueue'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                  if (_queue.isEmpty && !_busy)
                    Text(context.t('demoIdentityEmpty')),
                  for (final item in _queue)
                    Card(
                      child: ListTile(
                        title: Text(
                          context.t('demoIdentity_${item['scenario']}'),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((item['id'] as String).substring(0, 8)),
                            if (item['listingId'] case final String listing)
                              Text(
                                context.t('demoOwnershipListing', {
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
                                    child: Text(
                                      context.t('demoIdentityApprove'),
                                    ),
                                  ),
                                OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _refresh(
                                          reviewId: item['id'] as String,
                                          decision: 'demo_declined',
                                        ),
                                  child: Text(context.t('demoIdentityDecline')),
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
                  child: Text(context.t('contractRefresh')),
                ),
              ],
            )
          : Center(child: Text(context.t('contractSignIn'))),
    );
  }
}

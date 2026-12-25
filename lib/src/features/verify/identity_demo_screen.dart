import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/connected_api.dart';

/// Simulated identity or ownership review against the backend's
/// `/identity-checks` and `/ownership-checks` endpoints. It uses synthetic
/// evidence only and does not change real verification or official records.
class IdentityDemoScreen extends ConsumerStatefulWidget {
  final String _resource;
  final String? listingId;

  /// Staff queue only: the reviewer has no application of their own here.
  final bool reviewOnly;

  const IdentityDemoScreen({super.key, this.reviewOnly = false}) : _resource = 'identity-checks', listingId = null;
  const IdentityDemoScreen.ownership({super.key, required String this.listingId})
    : _resource = 'ownership-checks',
      reviewOnly = false;
  const IdentityDemoScreen.ownershipQueue({super.key})
    : _resource = 'ownership-checks',
      listingId = null,
      reviewOnly = true;

  @override
  ConsumerState<IdentityDemoScreen> createState() => _IdentityDemoScreenState();
}

class _IdentityDemoScreenState extends ConsumerState<IdentityDemoScreen> {
  Map<String, dynamic>? _request;
  List<Map<String, dynamic>> _queue = [];
  bool _canReview = false, _busy = false, _failed = false;
  String _scenario = 'sample_match';

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    if (_auth.isConnected) Future.microtask(_refresh);
  }

  Future<Map<String, dynamic>> _send(String method, List<String> parts, [Map<String, Object?>? body]) =>
      _auth.authenticated(
        (account) async => readApiObject(await account.sendAuthenticated(method, [widget._resource, ...parts], body: body)),
      );

  Future<void> _refresh({String? scenario, String? reviewId, String? decision}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final own = widget.listingId == null ? ['me'] : ['listings', widget.listingId!];
      if (scenario != null) await _send('POST', own, {'scenario': scenario});
      if (reviewId != null && decision != null) await _send('PUT', ['reviews', reviewId], {'decision': decision});
      final status = widget.reviewOnly ? const <String, dynamic>{} : await _send('GET', own);
      final reviewer = widget.reviewOnly || status['canReview'] == true;
      final queue = reviewer ? await _send('GET', ['reviews']) : null;
      if (!mounted) return;
      setState(() {
        _request = status['request'] as Map<String, dynamic>?;
        _canReview = reviewer;
        _queue = (queue?['items'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _request = null;
          _queue = [];
          _canReview = false;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _scenarioPicker() {
    return InfoCard(
      child: RadioGroup<String>(
        groupValue: _scenario,
        onChanged: (v) => setState(() => _scenario = v ?? _scenario),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final scenario in const ['sample_match', 'sample_incomplete'])
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.green,
                value: scenario,
                title: Text(context.t('demoIdentity_$scenario'), style: context.type.cardTitleMedium),
              ),
            const SizedBox(height: 8),
            PrimaryButton(label: context.t('demoIdentitySubmit'), onPressed: _busy ? null : () => _refresh(scenario: _scenario)),
          ],
        ),
      ),
    );
  }

  Widget _queueItem(Map<String, dynamic> item) {
    final id = item['id'] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('demoIdentity_${item['scenario']}'), style: context.type.cardTitle),
            LtrText(id.substring(0, 8), style: context.type.small),
            if (item['listingId'] case final String listing)
              Text(
                context.t('simulatedOwnershipListing', {'reference': listing.split('-').first}),
                style: context.type.small,
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (item['scenario'] == 'sample_match')
                  Expanded(
                    child: PrimaryButton(
                      label: context.t('demoIdentityApprove'),
                      onPressed: _busy ? null : () => _refresh(reviewId: id, decision: 'demo_approved'),
                    ),
                  ),
                if (item['scenario'] == 'sample_match') const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: context.t('demoIdentityDecline'),
                    onPressed: _busy ? null : () => _refresh(reviewId: id, decision: 'demo_declined'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = _auth.isConnected;
    final request = _request;
    final ownership = widget._resource == 'ownership-checks';
    final title = context.t(
      !ownership
          ? (widget.reviewOnly ? 'simulatedIdentityQueue' : 'demoIdentityTitle')
          : (widget.reviewOnly ? 'simulatedOwnershipQueue' : 'simulatedOwnershipTitle'),
    );
    final details = context.t(
      !ownership
          ? (widget.reviewOnly ? 'staffChecks' : 'demoIdentityDetails')
          : (widget.reviewOnly ? 'simulatedOwnershipQueueDetails' : 'simulatedOwnershipDetails'),
    );
    return Scaffold(
      backgroundColor: AppColors.sand,
      appBar: GlassAppBar(title: title),
      body: SafeArea(
        child: !connected
            ? EmptyState(icon: Icons.badge_outlined, title: title, body: context.t('needsConnection'))
            : ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Text(details, style: context.type.small),
                  const SizedBox(height: 14),
                  if (_busy) const LinearProgressIndicator(color: AppColors.green),
                  if (_failed)
                    ErrorState(message: context.t('demoIdentityLoadFailed'), onRetry: _refresh)
                  else if (request != null)
                    InfoCard(
                      child: Row(
                        children: [
                          const Icon(Icons.badge_outlined, color: AppColors.green),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.t('demoIdentity_${request['status']}'), style: context.type.cardTitle),
                                Text(context.t('demoIdentity_${request['scenario']}'), style: context.type.small),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (!_busy && !widget.reviewOnly)
                    _scenarioPicker(),
                  if (_canReview && !_failed) ...[
                    if (!widget.reviewOnly) ...[
                      const SizedBox(height: 22),
                      Text(context.t('demoIdentityQueue'), style: context.type.sectionHeading),
                    ],
                    const SizedBox(height: 10),
                    if (_queue.isEmpty && !_busy) Text(context.t('demoIdentityEmpty'), style: context.type.small),
                    for (final item in _queue) _queueItem(item),
                  ],
                  const SizedBox(height: 8),
                  TextLinkButton(label: context.t('reviewRefreshStatus'), onPressed: _busy ? () {} : _refresh),
                ],
              ),
      ),
    );
  }
}

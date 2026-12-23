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

/// Simulated identity review against the backend's `/identity-checks` endpoints.
/// It uses synthetic evidence only and does not change real verification.
class IdentitySimulatedScreen extends ConsumerStatefulWidget {
  const IdentitySimulatedScreen({super.key});

  @override
  ConsumerState<IdentitySimulatedScreen> createState() => _IdentitySimulatedScreenState();
}

class _IdentitySimulatedScreenState extends ConsumerState<IdentitySimulatedScreen> {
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
        (account) async => readApiObject(await account.sendAuthenticated(method, ['identity-checks', ...parts], body: body)),
      );

  Future<void> _refresh({String? scenario, String? reviewId, String? decision}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      if (scenario != null) await _send('POST', ['me'], {'scenario': scenario});
      if (reviewId != null && decision != null) await _send('PUT', ['reviews', reviewId], {'decision': decision});
      final status = await _send('GET', ['me']);
      final reviewer = status['canReview'] == true;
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
                title: Text(context.t('simulatedIdentity_$scenario'), style: context.type.cardTitleMedium),
              ),
            const SizedBox(height: 8),
            PrimaryButton(label: context.t('simulatedIdentitySubmit'), onPressed: _busy ? null : () => _refresh(scenario: _scenario)),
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
            Text(context.t('simulatedIdentity_${item['scenario']}'), style: context.type.cardTitle),
            LtrText(id.substring(0, 8), style: context.type.small),
            const SizedBox(height: 10),
            Row(
              children: [
                if (item['scenario'] == 'sample_match')
                  Expanded(
                    child: PrimaryButton(
                      label: context.t('simulatedIdentityApprove'),
                      onPressed: _busy ? null : () => _refresh(reviewId: id, decision: 'demo_approved'),
                    ),
                  ),
                if (item['scenario'] == 'sample_match') const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: context.t('simulatedIdentityDecline'),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('simulatedIdentityTitle')),
      body: SafeArea(
        child: !connected
            ? EmptyState(icon: Icons.badge_outlined, title: context.t('simulatedIdentityTitle'), body: context.t('needsConnection'))
            : ListView(
                padding: const EdgeInsets.all(AppDimens.screenPadding),
                children: [
                  Text(context.t('simulatedIdentityDetails'), style: context.type.small),
                  const SizedBox(height: 14),
                  if (_busy) const LinearProgressIndicator(color: AppColors.green),
                  if (_failed)
                    ErrorState(message: context.t('simulatedIdentityLoadFailed'), onRetry: _refresh)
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
                                Text(context.t('simulatedIdentity_${request['status']}'), style: context.type.cardTitle),
                                Text(context.t('simulatedIdentity_${request['scenario']}'), style: context.type.small),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (!_busy)
                    _scenarioPicker(),
                  if (_canReview && !_failed) ...[
                    const SizedBox(height: 22),
                    Text(context.t('simulatedIdentityQueue'), style: context.type.sectionHeading),
                    const SizedBox(height: 10),
                    if (_queue.isEmpty && !_busy) Text(context.t('simulatedIdentityEmpty'), style: context.type.small),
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

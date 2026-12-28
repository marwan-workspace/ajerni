import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/auth_controller.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../core/widgets/logo_loader.dart';
import '../../data/repositories/contract_review_repository.dart';

/// The private timeline of inspections and repairs for one rental, visible
/// only to its landlord and tenant.
class PropertyHistoryScreen extends ConsumerStatefulWidget {
  final String contractId;
  const PropertyHistoryScreen({super.key, required this.contractId});

  @override
  ConsumerState<PropertyHistoryScreen> createState() => _PropertyHistoryScreenState();
}

class _PropertyHistoryScreenState extends ConsumerState<PropertyHistoryScreen> {
  late final String _actor = ref.read(authControllerProvider).id;

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider.select((user) => user.id));
    if (actor.isEmpty || actor != _actor) {
      return Scaffold(
        appBar: GlassAppBar(title: context.t('propertyHistoryTitle')),
        body: SafeArea(child: ErrorState(message: context.t('propertyHistoryUnavailable'))),
      );
    }
    // A different agreement needs a new future, even if the router retains
    // this page. Leaving this account also disposes its private snapshot.
    return _AgreementHistory(key: ValueKey(widget.contractId), contractId: widget.contractId);
  }
}

class _AgreementHistory extends ConsumerStatefulWidget {
  const _AgreementHistory({required super.key, required this.contractId});
  final String contractId;

  @override
  ConsumerState<_AgreementHistory> createState() => _AgreementHistoryState();
}

class _AgreementHistoryState extends ConsumerState<_AgreementHistory> {
  late Future<List<PropertyHistoryEvent>> _events = _load();

  Future<List<PropertyHistoryEvent>> _load() =>
      ref.connected(() => ref.read(contractReviewRepositoryProvider).propertyHistory(widget.contractId));

  Future<void> _check() async {
    final request = _events;
    final shown = await request;
    final latest = await _load();
    if (!mounted || _events != request) return;
    if (latest.length == shown.length && latest.indexed.every((entry) {
      final (i, event) = entry;
      return event.kind == shown[i].kind && event.recordedAt == shown[i].recordedAt;
    })) {
      return;
    }
    setState(() => _events = SynchronousFuture(latest));
  }

  void _reload() => setState(() {
    _events = _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.sand,
    appBar: GlassAppBar(title: context.t('propertyHistoryTitle')),
    body: SafeArea(
      child: LiveRefresh(onCheck: _check, onUnavailable: (_) => _reload(), child: FutureBuilder(
        future: _events,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const LogoLoadingView();
          if (snapshot.hasError) {
            return ErrorState(message: context.t('propertyHistoryUnavailable'), onRetry: _reload);
          }
          final events = snapshot.requireData;
          return ListView(
            padding: const EdgeInsets.all(AppDimens.screenPadding),
            children: [
              NoteRow(context.t('propertyHistoryPrivate'), icon: Icons.lock_outline),
              const SizedBox(height: 18),
              if (events.isEmpty) EmptyState(icon: Icons.history, title: context.t('propertyHistoryEmpty')),
              for (final event in events)
                LinkCard(
                  icon: switch (event.kind) {
                    'repair_completed' => Icons.build_outlined,
                    'check_in' => Icons.login,
                    'check_out' => Icons.logout,
                    _ => Icons.fact_check_outlined,
                  },
                  title: context.t('propertyHistory_${event.kind}'),
                  subtitle: formatMoment(context, event.recordedAt),
                ),
            ],
          );
        },
      )),
    ),
  );
}

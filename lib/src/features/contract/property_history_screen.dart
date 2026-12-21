import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/glass_app_bar.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../auth/connected_account_screen.dart';

class PropertyHistoryScreen extends ConsumerWidget {
  const PropertyHistoryScreen({
    super.key,
    required this.contractId,
    required this.actor,
  });

  final String contractId;
  final String actor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(connectedAccountProvider)?.profile?.id;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? context.surfaces.page : AppColors.sand,
      appBar: GlassAppBar(title: context.t('propertyHistoryTitle')),
      body: current != actor
          ? Center(child: Text(context.t('contractSignIn')))
          : _HistoryEvents(
              key: ValueKey((actor, contractId)),
              contractId: contractId,
            ),
    );
  }
}

class _HistoryEvents extends ConsumerStatefulWidget {
  const _HistoryEvents({super.key, required this.contractId});
  final String contractId;

  @override
  ConsumerState<_HistoryEvents> createState() => _PropertyHistoryScreenState();
}

class _PropertyHistoryScreenState extends ConsumerState<_HistoryEvents> {
  late Future<List<PropertyHistoryEvent>> _events;

  @override
  void initState() {
    super.initState();
    _events = _load();
  }

  Future<List<PropertyHistoryEvent>> _load() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(
        () => ref
            .read(contractReviewRepositoryProvider)
            .propertyHistory(widget.contractId),
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _events,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ErrorState(
            message: context.t('propertyHistoryUnavailable'),
            onRetry: () => setState(() {
              _events = _load();
            }),
          );
        }
        final events = snapshot.requireData;
        final dates = MaterialLocalizations.of(context);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.t('propertyHistoryPrivate'),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (events.isEmpty)
                  EmptyState(
                    icon: Icons.history,
                    title: context.t('propertyHistoryEmpty'),
                  ),
                for (final event in events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: colors.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.outlineVariant),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        leading: Icon(Icons.history, color: colors.primary),
                        title: Text(
                          context.t('propertyHistory_${event.kind}'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          dates.formatMediumDate(event.recordedAt.toLocal()),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

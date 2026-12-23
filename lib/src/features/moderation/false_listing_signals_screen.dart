import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/listing_moderation_repository.dart';
import '../auth/connected_account_screen.dart';
import '../listing/public_discovery_screen.dart';

class FalseListingSignalsScreen extends ConsumerWidget {
  const FalseListingSignalsScreen({super.key, required this.actorId});

  final String actorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != actorId) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(context.t('connectedSignIn'))),
      );
    }
    return _ReviewerSignals(key: ValueKey(actorId));
  }
}

class _ReviewerSignals extends ConsumerStatefulWidget {
  const _ReviewerSignals({super.key});

  @override
  ConsumerState<_ReviewerSignals> createState() =>
      _FalseListingSignalsScreenState();
}

class _FalseListingSignalsScreenState extends ConsumerState<_ReviewerSignals> {
  late Future<List<FalseListingSignal>> _signals;

  @override
  void initState() {
    super.initState();
    _signals = _load();
  }

  Future<List<FalseListingSignal>> _load() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(
        () =>
            ref.read(listingModerationRepositoryProvider).falseListingSignals(),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('falseListingsTitle')),
        actions: [
          IconButton(
            tooltip: context.t('reviewRefreshQueue'),
            onPressed: () => setState(() {
              _signals = _load();
            }),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder(
        future: _signals,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: context.t('falseListingsUnavailable'),
              onRetry: () => setState(() {
                _signals = _load();
              }),
            );
          }
          final signals = snapshot.requireData;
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
                            Icons.rule_outlined,
                            size: 20,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.t('falseListingsExplanation'),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (signals.isEmpty)
                    EmptyState(
                      icon: Icons.verified_outlined,
                      title: context.t('falseListingsEmpty'),
                    ),
                  for (final signal in signals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: colors.surface,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: colors.outlineVariant),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.flag_outlined,
                                color: colors.error,
                              ),
                              title: Text(
                                context.t(
                                  signal.sharedGallery
                                      ? 'falseListingsSharedGallery'
                                      : 'falseListingsSamePhoto',
                                ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.secondaryContainer,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        context.t('falseListingsEvidenceBadge'),
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color:
                                                  colors.onSecondaryContainer,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${context.t('falseListingsReasonLabel')}: ${context.t('falseListingsReasonDetail')}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            for (final item in [signal.first, signal.second])
                              ListTile(
                                title: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(item.city),
                                trailing: const DirectionalIcon(
                                  Icons.chevron_right,
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        PublicListingDetailScreen(id: item.id),
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton.icon(
                                  onPressed: () => Navigator.of(context).pop(),
                                  icon: const Icon(
                                    Icons.gavel_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    context.t('falseListingsOpenQueue'),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

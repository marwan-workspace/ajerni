import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/listing_moderation_repository.dart';
import '../auth/connected_account_screen.dart';
import '../listing/public_discovery_screen.dart';

class FalseListingSignalsScreen extends ConsumerStatefulWidget {
  const FalseListingSignalsScreen({super.key, required this.actorId});

  final String actorId;

  @override
  ConsumerState<FalseListingSignalsScreen> createState() =>
      _FalseListingSignalsScreenState();
}

class _FalseListingSignalsScreenState
    extends ConsumerState<FalseListingSignalsScreen> {
  late Future<List<FalseListingSignal>> _signals;

  @override
  void initState() {
    super.initState();
    final actor = ref.read(connectedAccountProvider)?.profile?.id;
    _signals = actor == widget.actorId ? _load() : Future.value(const []);
  }

  Future<List<FalseListingSignal>> _load() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(
        () =>
            ref.read(listingModerationRepositoryProvider).falseListingSignals(),
      );

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('falseListingsTitle')),
        actions: [
          if (actor == widget.actorId)
            IconButton(
              tooltip: context.t('contractRefresh'),
              onPressed: () => setState(() => _signals = _load()),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: actor != widget.actorId
          ? Center(child: Text(context.t('connectedSignIn')))
          : FutureBuilder(
              future: _signals,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorState(
                    message: context.t('falseListingsUnavailable'),
                    onRetry: () => setState(() => _signals = _load()),
                  );
                }
                final signals = snapshot.requireData;
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(context.t('falseListingsExplanation')),
                    if (signals.isEmpty) Text(context.t('falseListingsEmpty')),
                    for (final signal in signals)
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.flag_outlined),
                              title: Text(context.t('falseListingsSamePhoto')),
                            ),
                            for (final item in [signal.first, signal.second])
                              ListTile(
                                title: Text(item.title),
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
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../auth/connected_account_screen.dart';

class PropertyHistoryScreen extends ConsumerStatefulWidget {
  const PropertyHistoryScreen({
    super.key,
    required this.contractId,
    required this.actor,
  });

  final String contractId;
  final String actor;

  @override
  ConsumerState<PropertyHistoryScreen> createState() =>
      _PropertyHistoryScreenState();
}

class _PropertyHistoryScreenState extends ConsumerState<PropertyHistoryScreen> {
  late Future<List<PropertyHistoryEvent>> _events;

  @override
  void initState() {
    super.initState();
    final actor = ref.read(connectedAccountProvider)?.profile?.id;
    _events = actor == widget.actor ? _load() : Future.value(const []);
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
    final actor = ref.watch(connectedAccountProvider)?.profile?.id;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('propertyHistoryTitle'))),
      body: actor != widget.actor
          ? Center(child: Text(context.t('contractSignIn')))
          : FutureBuilder(
              future: _events,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ErrorState(
                    message: context.t('propertyHistoryUnavailable'),
                    onRetry: () => setState(() => _events = _load()),
                  );
                }
                final events = snapshot.requireData;
                final dates = MaterialLocalizations.of(context);
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(context.t('propertyHistoryPrivate')),
                    if (events.isEmpty) Text(context.t('propertyHistoryEmpty')),
                    for (final event in events)
                      ListTile(
                        title: Text(context.t('propertyHistory_${event.kind}')),
                        subtitle: Text(
                          dates.formatMediumDate(event.recordedAt.toLocal()),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

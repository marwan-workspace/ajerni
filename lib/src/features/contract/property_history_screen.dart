import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(context.t('propertyHistoryTitle'))),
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
    );
  }
}

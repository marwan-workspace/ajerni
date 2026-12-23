import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/listing_reports_repository.dart';
import '../auth/connected_account_screen.dart';

class ConnectedReportListingButton extends StatelessWidget {
  const ConnectedReportListingButton({super.key, required this.propertyId});

  final String propertyId;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.flag_outlined),
    label: Text(context.t('listingReportAction')),
    onPressed: () => _openForm(
      context,
      (actorId) => _ReportForm(actorId: actorId, propertyId: propertyId),
    ),
  );
}

class ConnectedListingReportsTile extends StatelessWidget {
  const ConnectedListingReportsTile({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.flag_outlined),
    title: Text(context.t('listingReportsTitle')),
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _ReportHistory())),
  );
}

Future<bool?> _openForm(
  BuildContext context,
  Widget Function(String actorId) form,
) async {
  final actorId = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(connectedAccountProvider)?.profile?.id;
  if (actorId == null) return null;
  return showDialog<bool>(
    context: context,
    builder: (_) => Consumer(
      builder: (context, ref, _) =>
          ref.watch(connectedAccountProvider)?.profile?.id == actorId
          ? form(actorId)
          : const SizedBox.shrink(),
    ),
  );
}

class _ReportHistory extends ConsumerWidget {
  const _ReportHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actorId = ref.watch(connectedAccountProvider)?.profile?.id;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('listingReportsTitle'))),
      body: actorId == null
          ? Center(child: Text(context.t('connectedSignIn')))
          : _ReportPages(key: ValueKey(actorId)),
    );
  }
}

class _ReportPages extends ConsumerStatefulWidget {
  const _ReportPages({super.key});

  @override
  ConsumerState<_ReportPages> createState() => _ReportPagesState();
}

class _ReportPagesState extends ConsumerState<_ReportPages> {
  final _items = <ListingReportReceipt>[];
  String? _cursor;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => ref
                .read(listingReportsRepositoryProvider)
                .list(cursor: refresh ? null : _cursor),
          );
      if (!mounted) return;
      setState(() {
        if (refresh) _items.clear();
        _items.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _load(refresh: true),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        for (final row in _items)
          ListTile(
            title: Text(context.t('reportReason_${row.reason.wireName}')),
            subtitle: Text(
              '${context.t('reportStatus_${row.status.name}')} · '
              '${MaterialLocalizations.of(context).formatMediumDate(row.createdAt.toLocal())}',
            ),
            trailing: const DirectionalIcon(Icons.chevron_right),
            onTap: () async {
              final updated = await _openForm(
                context,
                (actorId) => _ReportForm(actorId: actorId, report: row),
              );
              if (updated == true && mounted) await _load(refresh: true);
            },
          ),
        if (_loading) const Center(child: CircularProgressIndicator()),
        if (_failed)
          ErrorState(
            message: context.t('connectedAccountError'),
            onRetry: () => _load(refresh: true),
          ),
        if (!_loading && !_failed && _items.isEmpty)
          Center(child: Text(context.t('listingReportsEmpty'))),
        if (!_loading && !_failed && _cursor != null)
          TextButton(
            onPressed: _load,
            child: Text(context.t('listingReportsMore')),
          ),
      ],
    ),
  );
}

class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({required this.actorId, this.propertyId, this.report});

  final String actorId;
  final String? propertyId;
  final ListingReportReceipt? report;

  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  final _text = TextEditingController();
  ListingReportReason _reason = ListingReportReason.misleadingInformation;
  late Future<ListingAppealStatus?>? _existing = widget.report == null
      ? null
      : _findAppeal();
  ({ListingReportReason reason, String details})? _payload;
  String? _commandKey;
  bool _busy = false;
  String? _error;

  Future<ListingAppealStatus?> _findAppeal() => ref
      .read(connectedAccountProvider.notifier)
      .runAuthenticated(
        () => ref.read(listingReportsRepositoryProvider).appeal(
          widget.report!.id,
        ),
      );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final text = _text.text.trim();
    final report = widget.report;
    if (report != null && text.isEmpty) {
      setState(() => _error = 'listingAppealRequired');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(listingReportsRepositoryProvider);
      if (report == null) {
        final payload = (reason: _reason, details: text);
        if (_payload != payload) {
          _payload = payload;
          _commandKey = newConnectedCommandKey();
        }
        await ref
            .read(connectedAccountProvider.notifier)
            .runAuthenticated(
              () => repository.submit(
                widget.propertyId!,
                payload.reason,
                payload.details,
                commandKey: _commandKey!,
              ),
            );
      } else {
        await ref
            .read(connectedAccountProvider.notifier)
            .runAuthenticated(() => repository.submitAppeal(report.id, text));
      }
      if (!mounted ||
          ref.read(connectedAccountProvider)?.profile?.id != widget.actorId) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('listingReportRecorded'))),
      );
      Navigator.of(context).pop(true);
    } on ConnectedApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = switch (error.status) {
            403 => 'listingReportForbidden',
            409 => 'listingReportChanged',
            _ => 'connectedAccountError',
          };
          if (error.status == 409 && report != null) _existing = _findAppeal();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'connectedAccountError';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ListingAppealStatus?>(
    future: _existing,
    builder: (context, state) {
      final report = widget.report;
      final creating = report == null;
      final loading = state.connectionState == ConnectionState.waiting;
      final canAppeal =
          report?.status == ListingReportStatus.dismissed &&
          !loading &&
          !state.hasError &&
          state.data == null;
      return AlertDialog(
        scrollable: true,
        title: Text(
          context.t(creating ? 'listingReportAction' : 'listingAppealTitle'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (creating)
              DropdownButtonFormField<ListingReportReason>(
                initialValue: _reason,
                isExpanded: true,
                items: [
                  for (final reason in ListingReportReason.values)
                    DropdownMenuItem(
                      value: reason,
                      child: Text(context.t('reportReason_${reason.wireName}')),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (reason) => setState(() => _reason = reason!),
              ),
            if (report != null)
              Text(context.t('reportStatus_${report.status.name}')),
            if (state.data case final appeal?)
              Text(context.t('appealStatus_${appeal.wireName}')),
            if (creating || canAppeal)
              TextField(
                controller: _text,
                enabled: !_busy,
                maxLength: 1000,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: context.t(
                    creating ? 'listingReportDetails' : 'listingAppealGrounds',
                  ),
                ),
              ),
            if (loading || _busy) const LinearProgressIndicator(),
            if (_error case final error?) Text(context.t(error)),
            if (state.hasError)
              ErrorState(
                message: context.t('connectedAccountError'),
                onRetry: () => setState(() {
                  _existing = _findAppeal();
                }),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          if (creating || canAppeal)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                context.t(
                  creating ? 'listingReportAction' : 'listingAppealAction',
                ),
              ),
            ),
        ],
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/conversation_reports_repository.dart';
import '../../data/repositories/listing_reports_repository.dart';

Future<void> reportListing(BuildContext context, String propertyId) => _report(
  context,
  title: 'listingReportAction',
  details: 'listingReportDetails',
  reasons: [for (final reason in ListingReportReason.values) reason.wireName],
  submit: (ref, reason, details, key) => ref
      .read(listingReportsRepositoryProvider)
      .submit(
        propertyId,
        ListingReportReason.values.firstWhere((value) => value.wireName == reason),
        details,
        commandKey: key,
      ),
);

/// Reports the other person, or one message when [messageId] is given.
Future<void> reportConversation(BuildContext context, String conversationId, {String? messageId}) => _report(
  context,
  title: messageId == null ? 'conversationReportAccount' : 'conversationReportMessage',
  body: 'conversationReportSharing',
  details: 'conversationReportDetails',
  reasons: const ['suspected_fraud', 'inappropriate_content', 'other'],
  submit: (ref, reason, details, key) =>
      ref.read(conversationReportsRepositoryProvider).submit(conversationId, messageId, reason, details, key),
);

typedef _Submit = Future<void> Function(WidgetRef ref, String reason, String details, String key);

Future<void> _report(
  BuildContext context, {
  required String title,
  required String details,
  required List<String> reasons,
  required _Submit submit,
  String? body,
}) async {
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _ReportDialog(title: title, body: body, details: details, reasons: reasons, submit: submit),
  );
  if (sent == true && context.mounted) showNotice(context, 'conversationReportSent');
}

class _ReportDialog extends ConsumerStatefulWidget {
  final String title;
  final String? body;
  final String details;
  final List<String> reasons;
  final _Submit submit;
  const _ReportDialog({
    required this.title,
    required this.body,
    required this.details,
    required this.reasons,
    required this.submit,
  });

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  final _details = TextEditingController();
  late String _reason = widget.reasons.first;
  ({String reason, String details, String key})? _attempt;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _details.text.trim();
    var attempt = _attempt;
    if (attempt == null || attempt.reason != _reason || attempt.details != text) {
      attempt = _attempt = (reason: _reason, details: text, key: newConnectedCommandKey());
    }
    final (:reason, :details, :key) = attempt;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.connected(() => widget.submit(ref, reason, details, key));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error) {
          ConnectedApiException(status: 403) => 'listingReportForbidden',
          ConnectedApiException(status: 409) => 'listingReportChanged',
          _ => 'connectedAccountError',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      scrollable: true,
      title: Text(context.t(widget.title)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.body != null) ...[
            Text(context.t(widget.body!), style: context.type.small),
            const SizedBox(height: 14),
          ],
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            items: [
              for (final reason in widget.reasons)
                DropdownMenuItem(value: reason, child: Text(context.t('reportReason_$reason'))),
            ],
            onChanged: _busy ? null : (reason) => _reason = reason ?? _reason,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _details,
            enabled: !_busy,
            maxLength: 1000,
            maxLines: 4,
            decoration: InputDecoration(hintText: context.t(widget.details)),
          ),
          if (_busy) const BusyBar(),
          if (_error != null) ErrorNote(_error!),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(context.t('cancel'))),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(context.t('conversationReportSubmit'))),
      ],
    ),
  );
}

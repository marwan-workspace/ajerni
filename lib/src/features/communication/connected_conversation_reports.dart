import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/conversation_reports_repository.dart';
import '../auth/connected_account_screen.dart';

Future<void> openConversationReport(
  BuildContext context, {
  required String thread,
  required String actor,
  String? message,
}) async {
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) =>
        _SubmitReport(thread: thread, actor: actor, message: message),
  );
  if (context.mounted && sent == true) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.t('conversationReportSent'))),
    );
  }
}

class _SubmitReport extends ConsumerStatefulWidget {
  const _SubmitReport({
    required this.thread,
    required this.actor,
    this.message,
  });
  final String thread, actor;
  final String? message;

  @override
  ConsumerState<_SubmitReport> createState() => _SubmitReportState();
}

class _SubmitReportState extends ConsumerState<_SubmitReport> {
  final _details = TextEditingController();
  String _reason = 'suspected_fraud';
  String? _key;
  bool _busy = false, _failed = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final repo = ref.read(conversationReportsRepositoryProvider);
      final key = _key ??= newConnectedCommandKey();
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repo.submit(
              widget.thread,
              widget.message,
              _reason,
              _details.text.trim(),
              key,
            ),
          );
      if (mounted) Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
        if (error is ConnectedApiException &&
            error.status >= 400 &&
            error.status < 500) {
          _key = null;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    return AlertDialog(
      title: Text(
        context.t(
          widget.message == null
              ? 'conversationReportAccount'
              : 'conversationReportMessage',
        ),
      ),
      content: allowed
          ? SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('conversationReportSharing')),
                  DropdownButton<String>(
                    value: _reason,
                    onChanged: _key != null || _busy
                        ? null
                        : (reason) {
                            if (reason != null) {
                              setState(() {
                                _reason = reason;
                              });
                            }
                          },
                    items: [
                      for (final reason in [
                        'suspected_fraud',
                        'inappropriate_content',
                        'other',
                      ])
                        DropdownMenuItem(
                          value: reason,
                          child: Text(context.t('reportReason_$reason')),
                        ),
                    ],
                  ),
                  TextField(
                    controller: _details,
                    enabled: _key == null && !_busy,
                    maxLength: 1000,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: context.t('conversationReportDetails'),
                    ),
                  ),
                  if (_failed) Text(context.t('connectedAccountError')),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            )
          : Text(context.t('connectedSignIn')),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(context.t('cancel')),
        ),
        if (allowed)
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(context.t('conversationReportSubmit')),
          ),
      ],
    );
  }
}

class ConversationReportsScreen extends ConsumerStatefulWidget {
  const ConversationReportsScreen({
    super.key,
    required this.actor,
    this.initialStaffMode = false,
  });
  final String actor;
  final bool initialStaffMode;

  @override
  ConsumerState<ConversationReportsScreen> createState() =>
      _ConversationReportsScreenState();
}

class _ConversationReportsScreenState
    extends ConsumerState<ConversationReportsScreen> {
  List<ConversationReport> _items = [];
  String? _cursor;
  bool _loading = false, _failed = false, _mayReview = false;
  late bool _staff = widget.initialStaffMode;
  String _status = 'submitted';

  bool get _sameActor =>
      ref.read(connectedAccountProvider)?.profile?.id == widget.actor;
  ConversationReportsRepository get _repo =>
      ref.read(conversationReportsRepositoryProvider);
  Future<T> _request<T>(Future<T> Function() action) =>
      ref.read(connectedAccountProvider.notifier).runAuthenticated(action);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading || !_sameActor) return;
    setState(() {
      _loading = true;
      _failed = false;
      if (!more) {
        _items = [];
        _cursor = null;
      }
    });
    try {
      final allowed = more ? _mayReview : await _request(_repo.mayReview);
      if (!mounted || !_sameActor) return;
      final staff = _staff && allowed;
      final page = await _request(
        () => _repo.list(
          staff: staff,
          status: staff ? _status : null,
          cursor: _cursor,
        ),
      );
      if (!mounted || !_sameActor) return;
      setState(() {
        _mayReview = allowed;
        _staff = staff;
        _items.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } on ConnectedApiException catch (error) {
      if (!mounted || !_sameActor) return;
      if (error.status == 403 && _staff) {
        setState(() {
          _mayReview = false;
          _staff = false;
          _items = [];
          _cursor = null;
          _failed = false;
        });
        return;
      }
      setState(() {
        _failed = true;
      });
    } on Exception {
      if (mounted) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _decide(String id, String decision) async {
    final rationale = await showDialog<String>(
      context: context,
      builder: (_) => _ReportDecision(actor: widget.actor, decision: decision),
    );
    if (!mounted || !_sameActor || rationale == null) return;
    setState(() {
      _loading = true;
    });
    try {
      await _request(() => _repo.decide(id, decision, rationale));
    } on ConnectedApiException catch (error) {
      if (mounted && _sameActor) {
        if (error.status == 403) {
          setState(() {
            _mayReview = false;
            _staff = false;
            _items = [];
            _cursor = null;
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.t(
                error.status == 403
                    ? 'moderationDenied'
                    : 'connectedAccountError',
              ),
            ),
          ),
        );
      }
    } on Exception {
      if (mounted && _sameActor) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.t('connectedAccountError'))),
        );
      }
    } finally {
      if (mounted && _sameActor) {
        setState(() {
          _loading = false;
        });
        await _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('conversationReportsTitle'))),
      body: !allowed
          ? Center(child: Text(context.t('connectedSignIn')))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_mayReview)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _staff,
                    title: Text(context.t('conversationReportReviewQueue')),
                    onChanged: _loading
                        ? null
                        : (value) {
                            setState(() {
                              _staff = value;
                            });
                            _load();
                          },
                  ),
                if (_staff)
                  DropdownButton<String>(
                    value: _status,
                    onChanged: _loading
                        ? null
                        : (value) {
                            if (value == null) return;
                            setState(() {
                              _status = value;
                            });
                            _load();
                          },
                    items: [
                      for (final status in [
                        'submitted',
                        'dismissed',
                        'escalated',
                      ])
                        DropdownMenuItem(
                          value: status,
                          child: Text(context.t('reportStatus_$status')),
                        ),
                    ],
                  ),
                if (_loading) const LinearProgressIndicator(),
                if (_failed)
                  TextButton(onPressed: _load, child: Text(context.t('retry'))),
                if (!_loading && !_failed && _items.isEmpty)
                  Text(context.t('conversationReportsEmpty')),
                for (final item in _items)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.t(
                              item.kind == 'message'
                                  ? 'conversationReportMessage'
                                  : 'conversationReportAccount',
                            ),
                          ),
                          Text(context.t('reportReason_${item.reason}')),
                          Text(context.t('reportStatus_${item.status}')),
                          if (item.subjectId case final String subject)
                            SelectableText(
                              context.t('conversationReportSubject', {
                                'id': subject,
                              }),
                            ),
                          if (item.details case final String details)
                            Text(details),
                          if (item.evidence case final String evidence)
                            SelectableText(evidence),
                          if (item.rationale case final String rationale)
                            Text(rationale),
                          if (_staff && item.status == 'submitted')
                            Wrap(
                              children: [
                                for (final decision in [
                                  'dismissed',
                                  'escalated',
                                ])
                                  TextButton(
                                    onPressed: _loading
                                        ? null
                                        : () => _decide(item.id, decision),
                                    child: Text(
                                      context.t(
                                        'conversationReportDecision_$decision',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                if (_cursor != null && !_loading && !_failed)
                  TextButton(
                    onPressed: () => _load(more: true),
                    child: Text(context.t('publicLoadMore')),
                  ),
              ],
            ),
    );
  }
}

class _ReportDecision extends ConsumerStatefulWidget {
  const _ReportDecision({required this.actor, required this.decision});
  final String actor, decision;

  @override
  ConsumerState<_ReportDecision> createState() => _ReportDecisionState();
}

class _ReportDecisionState extends ConsumerState<_ReportDecision> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allowed =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    return AlertDialog(
      title: Text(context.t('conversationReportDecision_${widget.decision}')),
      content: allowed
          ? TextField(
              controller: _text,
              autofocus: true,
              maxLength: 500,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.t('conversationReportRationale'),
              ),
            )
          : Text(context.t('connectedSignIn')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('cancel')),
        ),
        if (allowed)
          FilledButton(
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _text.text.trim()),
            child: Text(context.t('save')),
          ),
      ],
    );
  }
}

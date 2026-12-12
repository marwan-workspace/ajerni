import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/l10n/connected_time.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/tenancy_repository.dart';
import '../auth/connected_account_screen.dart';

class ConnectedInspectionReview extends ConsumerStatefulWidget {
  const ConnectedInspectionReview({
    super.key,
    required this.inspectionId,
    required this.actor,
  });

  final String inspectionId;
  final String actor;

  @override
  ConsumerState<ConnectedInspectionReview> createState() =>
      _ConnectedInspectionReviewState();
}

class _ConnectedInspectionReviewState
    extends ConsumerState<ConnectedInspectionReview> {
  Future<InspectionReview>? _review;

  void _reload() {
    if (ref.read(connectedAccountProvider)?.profile?.id != widget.actor) return;
    final repository = ref.read(tenancyRepositoryProvider);
    final pending = ref
        .read(connectedAccountProvider.notifier)
        .runAuthenticated(
          () => repository.inspectionReview(widget.inspectionId),
        );
    setState(() {
      _review = pending;
    });
  }

  Future<void> _open(InspectionReviewDecision decision) async {
    final refresh = await showDialog<bool>(
      context: context,
      builder: (_) => _ResponseDialog(
        inspectionId: widget.inspectionId,
        actor: widget.actor,
        decision: decision,
      ),
    );
    if (mounted && refresh == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountProvider)?.profile?.id != widget.actor) {
      return const SizedBox.shrink();
    }
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(context.t('inspectionReviewTitle')),
      onExpansionChanged: (open) {
        if (open) _reload();
      },
      children: [
        FutureBuilder<InspectionReview>(
          future: _review,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: _reload,
                child: Text(context.t('retry')),
              );
            }
            final review = snapshot.requireData;
            final response = review.response;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (response == null)
                  Text(context.t('inspectionReviewPending'))
                else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      context.t('inspectionReview_${response.decision.name}'),
                    ),
                    subtitle: Text(
                      [
                        formatConnectedLocalTime(context, response.recordedAt),
                        if (response.note case final String note) note,
                      ].join('\n'),
                    ),
                  ),
                Wrap(
                  children: [
                    if (review.mayRespond)
                      for (final decision in InspectionReviewDecision.values)
                        TextButton(
                          onPressed: () => _open(decision),
                          child: Text(
                            context.t(
                              'inspectionReviewAction_${decision.name}',
                            ),
                          ),
                        ),
                    TextButton(
                      onPressed: _reload,
                      child: Text(context.t('inspectionReviewRefresh')),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ResponseDialog extends ConsumerStatefulWidget {
  const _ResponseDialog({
    required this.inspectionId,
    required this.actor,
    required this.decision,
  });

  final String inspectionId;
  final String actor;
  final InspectionReviewDecision decision;

  @override
  ConsumerState<_ResponseDialog> createState() => _ResponseDialogState();
}

class _ResponseDialogState extends ConsumerState<_ResponseDialog> {
  final _note = TextEditingController();
  bool _busy = false;
  bool _conflict = false;
  bool _failure = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy ||
        ref.read(connectedAccountProvider)?.profile?.id != widget.actor) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = false;
    });
    try {
      final repository = ref.read(tenancyRepositoryProvider);
      final note = _note.text.trim();
      await ref
          .read(connectedAccountProvider.notifier)
          .runAuthenticated(
            () => repository.respondToInspection(
              widget.inspectionId,
              widget.decision,
              note,
            ),
          );
      if (mounted) Navigator.pop(context, true);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _conflict = error is ConnectedApiException && error.status == 409;
        _failure = !_conflict;
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed =
        ref.watch(connectedAccountProvider)?.profile?.id == widget.actor;
    final required = widget.decision == InspectionReviewDecision.disagreed;
    return AlertDialog(
      title: Text(context.t('inspectionReviewAction_${widget.decision.name}')),
      content: allowed
          ? SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.t('inspectionReviewOnce')),
                  TextField(
                    controller: _note,
                    enabled: !_busy && !_conflict,
                    maxLength: 1000,
                    maxLines: 4,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.t(
                        required
                            ? 'inspectionReviewRequired'
                            : 'inspectionReviewOptional',
                      ),
                    ),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_conflict) Text(context.t('inspectionReviewConflict')),
                  if (_failure) Text(context.t('connectedAccountError')),
                ],
              ),
            )
          : Text(context.t('connectedSignIn')),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(context.t('cancel')),
        ),
        if (allowed && _conflict)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('inspectionReviewRefresh')),
          )
        else if (allowed)
          FilledButton(
            onPressed: _busy || (required && _note.text.trim().isEmpty)
                ? null
                : _submit,
            child: Text(context.t('save')),
          ),
      ],
    );
  }
}

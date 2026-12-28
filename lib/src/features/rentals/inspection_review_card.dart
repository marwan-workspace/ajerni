import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_localizations.dart';
import '../../core/providers/connected_call.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/journey_widgets.dart';
import '../../core/widgets/live_refresh.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/tenancy_repository.dart';

/// The other side agrees or disagrees with an inspection report, once.
class InspectionReviewCard extends ConsumerStatefulWidget {
  final String inspectionId;
  const InspectionReviewCard({super.key, required this.inspectionId});

  @override
  ConsumerState<InspectionReviewCard> createState() => _InspectionReviewCardState();
}

class _InspectionReviewCardState extends ConsumerState<InspectionReviewCard> {
  InspectionReview? _review;
  bool _busy = false;
  String? _error;

  TenancyRepository get _repository => ref.read(tenancyRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _run(() => _repository.inspectionReview(widget.inspectionId));
  }

  Future<void> _run(Future<InspectionReview> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final review = await ref.connected(action);
      if (mounted) setState(() => _review = review);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ConnectedApiException && error.status == 409
              ? 'inspectionReviewConflict'
              : 'connectedAccountError',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    if (_busy || _review?.response != null) return;
    final review = await ref.connected(() => _repository.inspectionReview(widget.inspectionId));
    if (mounted && !_busy) setState(() => _review = review);
  }

  Future<void> _respond(InspectionReviewDecision decision) async {
    final required = decision == InspectionReviewDecision.disagreed;
    final note = await askForNote(
      context,
      title: context.t('inspectionReviewAction_${decision.name}'),
      body: context.t('inspectionReviewOnce'),
      label: context.t(required ? 'inspectionReviewRequired' : 'inspectionReviewOptional'),
      required: required,
    );
    if (note != null && mounted) {
      await _run(() => _repository.respondToInspection(widget.inspectionId, decision, note));
    }
  }

  @override
  Widget build(BuildContext context) => LiveRefresh(onCheck: _check, child: _card(context));

  Widget _card(BuildContext context) {
    final review = _review;
    final response = review?.response;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('inspectionReviewTitle'), style: context.type.cardTitleMedium),
              const SizedBox(height: 6),
              if (_busy) const BusyBar(),
              if (_error != null) ...[
                ErrorNote(_error!),
                TextLinkButton(
                  label: context.t('inspectionReviewRefresh'),
                  onPressed: () => _run(() => _repository.inspectionReview(widget.inspectionId)),
                ),
              ],
              if (review != null && response == null)
                Text(context.t('inspectionReviewPending'), style: context.type.small),
              if (response != null) ...[
                StatusBadge(
                  context.t('inspectionReview_${response.decision.name}'),
                  tone: response.decision == InspectionReviewDecision.acknowledged ? StatusTone.good : StatusTone.bad,
                ),
                const SizedBox(height: 6),
                Text(
                  [formatMoment(context, response.recordedAt), ?response.note].join('\n'),
                  style: context.type.small,
                ),
              ],
              if (review != null && review.mayRespond) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: context.t('inspectionReviewAction_disagreed'),
                        onPressed: _busy ? null : () => _respond(InspectionReviewDecision.disagreed),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: context.t('inspectionReviewAction_acknowledged'),
                        onPressed: _busy ? null : () => _respond(InspectionReviewDecision.acknowledged),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

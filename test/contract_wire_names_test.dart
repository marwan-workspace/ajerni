import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('contract API strings are independent of Dart identifiers', () {
    for (final status in ContractStatus.values) {
      final contract = RentalContract.fromJson({
        'id': 'fixture',
        'tenantId': 'tenant',
        'lessorId': 'owner',
        'agreementType': 'rental',
        'status': status.wireName,
        'startsOn': '2026-12-01',
      });
      expect(contract.status, status);
    }
    expect(ContractStatus.pendingSignatures.wireName, 'pending_signatures');
    expect(
      ContractReviewDecision.changesRequested.wireName,
      'changes_requested',
    );
    for (final entry in {
      'awaiting_review': ContractReviewState.awaitingReview,
      'one_approved': ContractReviewState.oneApproved,
      'both_approved': ContractReviewState.bothApproved,
      'changes_requested': ContractReviewState.changesRequested,
    }.entries) {
      final result = ContractReviews.fromJson({
        'state': entry.key,
        'reviews': [
          {
            'id': 'review',
            'reviewerId': 'tenant',
            'decision': 'changes_requested',
          },
        ],
      });
      expect(result.state, entry.value);
      expect(
        result.items.single.decision,
        ContractReviewDecision.changesRequested,
      );
    }
  });
}

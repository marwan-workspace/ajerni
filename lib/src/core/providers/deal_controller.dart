import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/deal.dart';
import '../../data/models/listing.dart';
import '../../data/repositories/deal_repository.dart';
import 'repository_providers.dart';

/// Drives the single mock rental journey (offer → counter → verify → review
/// → sign → signed) that the 10 designed screens walk through together.
class DealController extends StateNotifier<Deal?> {
  final DealRepository _repo;
  DealController(this._repo) : super(null);

  void startOffer({
    required Listing listing,
    required String tenantName,
    required String tenantInitials,
    required num amount,
    required int durationMonths,
    required DateTime moveInDate,
    required String message,
  }) {
    state = Deal(
      listing: listing,
      tenantName: tenantName,
      tenantInitials: tenantInitials,
      offerAmount: amount,
      leaseDurationMonths: durationMonths,
      moveInDate: moveInDate,
      message: message,
      stage: DealStage.offerSent,
      leaseStart: moveInDate,
      leaseEnd: DateTime(moveInDate.year, moveInDate.month + durationMonths, moveInDate.day),
    );
  }

  /// Owner-initiated contract, started directly from one of their listings
  /// (My listings → Create a contract) instead of a tenant's offer. Terms
  /// are pre-filled from the listing, so this skips straight past the
  /// negotiation stages to verification — both sides still verify identity
  /// and sign before anything is final.
  void ownerStartsContract({
    required Listing listing,
    required String tenantName,
    required String tenantInitials,
    required num rentAmount,
    required int durationMonths,
    required DateTime moveInDate,
  }) {
    state = Deal(
      listing: listing,
      tenantName: tenantName,
      tenantInitials: tenantInitials,
      offerAmount: rentAmount,
      leaseDurationMonths: durationMonths,
      moveInDate: moveInDate,
      message: '',
      stage: DealStage.termsAccepted,
      leaseStart: moveInDate,
      leaseEnd: DateTime(moveInDate.year, moveInDate.month + durationMonths, moveInDate.day),
    );
  }

  void ownerSendsCounter(num amount) {
    final d = state;
    if (d == null) return;
    state = d.copyWith(counterAmount: amount, stage: DealStage.counterReceived);
  }

  void ownerAcceptsOriginalOffer() {
    final d = state;
    if (d == null) return;
    state = d.copyWith(clearCounter: true, stage: DealStage.termsAccepted);
  }

  void tenantAcceptsCounter() {
    final d = state;
    if (d == null) return;
    state = d.copyWith(stage: DealStage.termsAccepted);
  }

  void tenantDeclines() {
    final d = state;
    if (d == null) return;
    state = d.copyWith(stage: DealStage.none);
  }

  Future<void> startTenantVerification() async {
    final d = state;
    if (d == null) return;
    state = d.copyWith(tenantVerification: VerificationStatus.inProgress, stage: DealStage.verifying);
    await Future.delayed(const Duration(milliseconds: 900));
    final current = state;
    if (current == null) return;
    state = current.copyWith(tenantVerification: VerificationStatus.verified, stage: DealStage.verified);
  }

  void agreeToContract() {
    final d = state;
    if (d == null) return;
    state = d.copyWith(contractAgreed: true, stage: DealStage.contractReviewed);
  }

  void signContract() {
    final d = state;
    if (d == null) return;
    final now = DateTime.now();
    final listing = d.listing;
    final summary =
        '${listing.id}|${d.tenantName}|${listing.ownerName}|${d.agreedRent}|${d.leaseStart.toIso8601String()}|${d.leaseEnd.toIso8601String()}|$now';
    final hash = _repo.computeHash(summary);
    final contractNumber = _repo.generateContractNumber(now);
    final code = _repo.generateVerificationCode();
    state = d.copyWith(
      stage: DealStage.signed,
      ownerSignedAt: now.subtract(const Duration(minutes: 23)),
      tenantSignedAt: now,
      contractNumber: contractNumber,
      contractHash: hash,
      verificationCode: code,
    );
  }

  void reset() => state = null;
}

final dealControllerProvider = StateNotifierProvider<DealController, Deal?>(
  (ref) => DealController(ref.read(dealRepositoryProvider)),
);

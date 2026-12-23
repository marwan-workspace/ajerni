import 'listing.dart';

enum DealStage {
  none,
  offerSent,
  counterReceived,
  termsAccepted,
  verifying,
  verified,
  contractReviewed,
  signed,
}

enum VerificationStatus { notStarted, inProgress, verified }

/// The single mock "rental journey" that walks a sample deal from offer to
/// signed contract, exactly as traced by the 10 designed screens.
class Deal {
  final Listing listing;
  final String tenantName;
  final String tenantInitials;

  final int offerAmount;
  final int leaseDurationMonths;
  final DateTime moveInDate;
  final String message;

  final int? counterAmount;
  final DealStage stage;

  final VerificationStatus ownerVerification;
  final VerificationStatus tenantVerification;

  final bool contractAgreed;

  final String? contractNumber;
  final String? contractHash;
  final String? verificationCode;
  final DateTime? ownerSignedAt;
  final DateTime? tenantSignedAt;

  final DateTime leaseStart;
  final DateTime leaseEnd;

  const Deal({
    required this.listing,
    required this.tenantName,
    required this.tenantInitials,
    required this.offerAmount,
    required this.leaseDurationMonths,
    required this.moveInDate,
    required this.message,
    this.counterAmount,
    this.stage = DealStage.none,
    this.ownerVerification = VerificationStatus.verified,
    this.tenantVerification = VerificationStatus.notStarted,
    this.contractAgreed = false,
    this.contractNumber,
    this.contractHash,
    this.verificationCode,
    this.ownerSignedAt,
    this.tenantSignedAt,
    required this.leaseStart,
    required this.leaseEnd,
  });

  int get agreedRent => counterAmount ?? offerAmount;
  bool get bothSigned => ownerSignedAt != null && tenantSignedAt != null;

  Deal copyWith({
    int? offerAmount,
    int? leaseDurationMonths,
    DateTime? moveInDate,
    String? message,
    int? counterAmount,
    bool clearCounter = false,
    DealStage? stage,
    VerificationStatus? ownerVerification,
    VerificationStatus? tenantVerification,
    bool? contractAgreed,
    String? contractNumber,
    String? contractHash,
    String? verificationCode,
    DateTime? ownerSignedAt,
    DateTime? tenantSignedAt,
    DateTime? leaseStart,
    DateTime? leaseEnd,
  }) {
    return Deal(
      listing: listing,
      tenantName: tenantName,
      tenantInitials: tenantInitials,
      offerAmount: offerAmount ?? this.offerAmount,
      leaseDurationMonths: leaseDurationMonths ?? this.leaseDurationMonths,
      moveInDate: moveInDate ?? this.moveInDate,
      message: message ?? this.message,
      counterAmount: clearCounter ? null : (counterAmount ?? this.counterAmount),
      stage: stage ?? this.stage,
      ownerVerification: ownerVerification ?? this.ownerVerification,
      tenantVerification: tenantVerification ?? this.tenantVerification,
      contractAgreed: contractAgreed ?? this.contractAgreed,
      contractNumber: contractNumber ?? this.contractNumber,
      contractHash: contractHash ?? this.contractHash,
      verificationCode: verificationCode ?? this.verificationCode,
      ownerSignedAt: ownerSignedAt ?? this.ownerSignedAt,
      tenantSignedAt: tenantSignedAt ?? this.tenantSignedAt,
      leaseStart: leaseStart ?? this.leaseStart,
      leaseEnd: leaseEnd ?? this.leaseEnd,
    );
  }
}

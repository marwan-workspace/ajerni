import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Stands in for the signing Edge Function (handoff section 7.5): computes
/// a tamper-evident SHA-256 fingerprint and issues contract/verification
/// identifiers. A real backend replaces this 1:1 later.
abstract class DealRepository {
  String computeHash(String contractSummary);
  String generateContractNumber(DateTime now);
  String generateVerificationCode();
}

class MockDealRepository implements DealRepository {
  int _seq = 184;

  @override
  String computeHash(String contractSummary) {
    final bytes = utf8.encode(contractSummary);
    return sha256.convert(bytes).toString();
  }

  @override
  String generateContractNumber(DateTime now) {
    _seq++;
    return 'RC-${now.year}-${_seq.toString().padLeft(6, '0')}';
  }

  @override
  String generateVerificationCode() {
    _seq += 7;
    return 'AJ-${(100000 + _seq * 37 % 900000)}';
  }
}

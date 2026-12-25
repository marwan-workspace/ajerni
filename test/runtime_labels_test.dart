import 'package:ajerni_app/src/core/l10n/app_localizations.dart';
import 'package:ajerni_app/src/core/l10n/translations_ar.dart';
import 'package:ajerni_app/src/core/l10n/translations_en.dart';
import 'package:ajerni_app/src/data/repositories/connected_listing_repository.dart';
import 'package:ajerni_app/src/data/repositories/contract_review_repository.dart';
import 'package:ajerni_app/src/data/repositories/deposit_ledger_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_moderation_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_reports_repository.dart';
import 'package:ajerni_app/src/data/repositories/listing_viewings_repository.dart';
import 'package:ajerni_app/src/data/repositories/maintenance_assignment_repository.dart';
import 'package:ajerni_app/src/data/repositories/rental_offers_repository.dart';
import 'package:ajerni_app/src/data/repositories/tenancy_repository.dart';
import 'package:ajerni_app/src/features/listing/listing_search_interpreter.dart';
import 'package:ajerni_app/src/features/profile/info_screens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Iterable<String> _names(List<Enum> values) => values.map((value) => value.name);

/// Labels whose key is built from a backend value are invisible to the
/// analyzer, so a missing one would show its raw key on screen.
void main() {
  final families = <String, Iterable<String>>{
    'reportReason': ListingReportReason.values.map((v) => v.wireName),
    'reportStatus': _names(ListingReportStatus.values),
    'appealStatus': ModerationQueue.appeals.statuses,
    'moderation': _names(ModerationQueue.values),
    'contractDecision': ContractReviewDecision.values.map((v) => v.wireName),
    'contractStatus': ContractStatus.values.map((v) => v.wireName),
    'offer': _names(RentalOfferStatus.values),
    'offerConfirm': _names(RentalOfferDecision.values),
    'viewingState': _names(ViewingStatus.values),
    'viewingDecision': _names(ViewingAction.values),
    'tenancy': _names(TenancyArea.values),
    'tenancyHint': _names(TenancyArea.values),
    'tenancyCreate': _names(TenancyArea.values),
    'depositAction': DepositAction.values.map((v) => v.apiValue),
    'depositState': ['empty', 'hold_pending', 'hold_disputed', 'held', 'settlement_pending', 'settlement_disputed', 'returned', 'deducted'],
    'maintenanceCoordinator': _names(MaintenanceCoordinator.values),
    'inspectionReview': _names(InspectionReviewDecision.values),
    'inspectionReviewAction': _names(InspectionReviewDecision.values),
    'smartSearchIssue': _names(ListingSearchIssue.values),
    for (final kind in ['help', 'helpBody']) kind: helpTopics.keys,
    for (final kind in ['privacy', 'privacyBody']) kind: privacyTopics.keys,
    'months': ['one', 'two', 'few', 'many'],
    'homes': ['one', 'two', 'few', 'many'],
  };
  for (final (language, strings) in [('en', enStrings), ('ar', arStrings)]) {
    test('every runtime label exists ($language)', () {
      expect([
        for (final MapEntry(key: family, :value) in families.entries)
          for (final name in value)
            if (!strings.containsKey('${family}_$name')) '${family}_$name',
      ], isEmpty);
    });
  }

  test('Arabic counts use the right plural form', () {
    const ar = AppLocalizations(Locale('ar'));
    expect(ar.count('months', 1), 'شهر واحد');
    expect(ar.count('months', 6), '6 أشهر');
    expect(ar.count('months', 12), '12 شهراً');
  });

  test('a two-language title shows one language', () {
    const stored = 'Sunny two bedroom · Khalda · شقة مشمسة';
    expect(bilingualTitle(stored, arabic: false), 'Sunny two bedroom');
    expect(bilingualTitle(stored, arabic: true), 'شقة مشمسة');
    expect(bilingualTitle('Only English', arabic: true), 'Only English');
  });

  test('both languages define the same labels', () {
    expect(enStrings.keys.toSet().difference(arStrings.keys.toSet()), isEmpty);
    expect(arStrings.keys.toSet().difference(enStrings.keys.toSet()), isEmpty);
  });
}

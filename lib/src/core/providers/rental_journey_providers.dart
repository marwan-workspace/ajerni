import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/listing.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_listing_repository.dart';
import '../../data/repositories/contract_review_repository.dart';
import '../../data/repositories/rental_offers_repository.dart';
import 'auth_controller.dart';
import 'repository_providers.dart';

/// Pages are 20 rows each, so this caps a list at 200 rows.
const _maxPages = 10;

/// Every offer the signed-in person sent or received, open ones first.
final rentalOffersProvider = FutureProvider<List<RentalOffer>>((ref) async {
  final userId = ref.watch(authControllerProvider.select((user) => user.id));
  final auth = ref.read(authControllerProvider.notifier);
  if (userId.isEmpty || !auth.isConnected) return const [];
  final offers = <RentalOffer>[];
  String? cursor;
  for (var i = 0; i < _maxPages; i++) {
    final page = await auth.authenticated((account) => RentalOffersRepository(account).list(cursor: cursor));
    offers.addAll(page.items);
    cursor = page.nextCursor;
    if (cursor == null) break;
  }
  int rank(RentalOffer offer) => offer.isOpen ? 0 : (offer.status == RentalOfferStatus.accepted ? 1 : 2);
  return offers..sort((a, b) => rank(a).compareTo(rank(b)));
});

/// One offer with its full history of terms.
final rentalOfferProvider = FutureProvider.autoDispose.family<RentalOffer, String>((ref, id) {
  ref.watch(authControllerProvider.select((user) => user.id));
  return ref.read(authControllerProvider.notifier).authenticated((account) => RentalOffersRepository(account).get(id));
});

final rentalContractsProvider = FutureProvider<List<RentalContract>>((ref) async {
  final userId = ref.watch(authControllerProvider.select((user) => user.id));
  final auth = ref.read(authControllerProvider.notifier);
  if (userId.isEmpty || !auth.isConnected) return const [];
  final contracts = <RentalContract>[];
  String? cursor;
  for (var i = 0; i < _maxPages; i++) {
    final page = await auth.authenticated((account) => ContractReviewRepository(account).list(cursor: cursor));
    contracts.addAll(page.items);
    cursor = page.nextCursor;
    if (cursor == null) break;
  }
  return contracts;
});

final rentalContractProvider = FutureProvider.autoDispose.family<RentalContract, String>((ref, id) {
  ref.watch(authControllerProvider.select((user) => user.id));
  return ref
      .read(authControllerProvider.notifier)
      .authenticated((account) => ContractReviewRepository(account).get(id));
});

/// The home an offer or contract is about. A home leaves the public listings
/// once it is reserved, so this falls back to the owner's private copy, then
/// to what this phone last saw of the public listing. Null when unknown.
final journeyHomeProvider = FutureProvider.family<Listing?, String>((ref, id) async {
  ref.watch(authControllerProvider.select((user) => user.id));
  final auth = ref.read(authControllerProvider.notifier);
  final prefs = await SharedPreferences.getInstance();
  final key = 'ajerni_seen_home_$id';
  try {
    final home = await ref.read(listingRepositoryProvider).getListingById(id);
    if (home != null) {
      if (auth.isConnected) await prefs.setString(key, jsonEncode(_snapshot(home)));
      return home;
    }
  } on Exception {
    // Fall through to the private and remembered copies.
  }
  if (!auth.isConnected) return null;
  // The two sides of an offer or contract still get the name and cover photo.
  try {
    final row = await auth.authenticated(
      (account) async => readApiObject(await account.sendAuthenticated('GET', ['properties', 'deals', id])),
    );
    final cover = row['cover'] as String?;
    final home = listingFromBackend({
      ...row,
      if (cover != null) 'coverPhotoId': 'data:image/webp;base64,$cover',
    }, photoUrlBuilder: (_, photo) => photo);
    if (home != null) return home;
  } on Exception {
    // Not part of a deal about this home.
  }
  try {
    final row = await auth.authenticated(
      (account) async => readApiObject(await account.sendAuthenticated('GET', ['properties', 'mine', id])),
    );
    final home = listingFromBackend(row);
    if (home != null) return home;
  } on Exception {
    // Not this person's listing.
  }
  final saved = prefs.getString(key);
  return saved == null ? null : listingFromBackend(jsonDecode(saved) as Map<String, dynamic>);
});

Map<String, Object?> _snapshot(Listing home) => {
  'id': home.id,
  'title': '${home.titleEn} · ${home.titleAr}',
  'city': home.cityEn,
  'neighborhood': home.areaEn,
  'monthlyRent': {'amount': '${home.priceJod}', 'currency': 'JOD'},
  'bedrooms': home.beds,
  'bathrooms': home.baths,
  'areaSqm': home.areaSqm,
};

typedef ContractVersionRef = ({String contract, String version});

/// Who approved one version of a contract, and its locked review copy.
final contractReviewsProvider = FutureProvider.autoDispose.family<ContractReviews, ContractVersionRef>((ref, id) {
  ref.watch(authControllerProvider.select((user) => user.id));
  return ref
      .read(authControllerProvider.notifier)
      .authenticated((account) => ContractReviewRepository(account).reviews(id.contract, id.version));
});

/// Who has signed one version (simulated signatures only).
final signingStatusProvider = FutureProvider.autoDispose.family<SimulatedSigningStatus, ContractVersionRef>((ref, id) {
  ref.watch(authControllerProvider.select((user) => user.id));
  return ref
      .read(authControllerProvider.notifier)
      .authenticated((account) => ContractReviewRepository(account).simulatedSigningStatus(id.contract, id.version));
});

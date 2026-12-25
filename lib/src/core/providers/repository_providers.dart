import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/connected_accounts.dart';
import '../../data/repositories/connected_api.dart';
import '../../data/repositories/connected_listing_repository.dart';
import '../../data/repositories/listing_repository.dart';
import '../../data/repositories/owner_listing_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/admin_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/deal_repository.dart';
import 'auth_controller.dart';

/// Listings come from the backend when the app is built with the connected
/// settings; otherwise the original mock listings are used.
final listingRepositoryProvider = Provider<ListingRepository>((ref) {
  final local = MockListingRepository();
  if (!ref.watch(connectedAccountsEnabledProvider)) return local;
  return ConnectedListingRepository(ref.watch(connectedApiProvider), local);
});
final notificationRepositoryProvider = Provider<NotificationRepository>((ref) => MockNotificationRepository());
final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => MockAdminRepository(ref.read(listingRepositoryProvider)),
);
final authRepositoryProvider = Provider<AuthRepository>((ref) => MockAuthRepository());
final dealRepositoryProvider = Provider<DealRepository>((ref) => MockDealRepository());

final listingsProvider = FutureProvider((ref) => ref.read(listingRepositoryProvider).getListings());
final listingByIdProvider = FutureProvider.family(
  (ref, String id) => ref.read(listingRepositoryProvider).getListingById(id),
);

/// Ordered backend photo URLs for a listing's gallery when connected.
final listingPhotoUrlsProvider = FutureProvider.family<List<String>, String>((ref, id) async {
  final repo = ref.watch(listingRepositoryProvider);
  if (repo is! ConnectedListingRepository) return const [];
  try {
    return await repo.getListingPhotoUrls(id);
  } catch (_) {
    return const [];
  }
});

final reportsProvider = FutureProvider((ref) => ref.read(adminRepositoryProvider).getReports());
final myListingsProvider = FutureProvider.family(
  (ref, String ownerId) => ref.read(listingRepositoryProvider).getListingsByOwner(ownerId),
);

/// The signed-in lessor's own listings with status, for the connected owner
/// home snapshot and My Listings screen (handoff section 12).
/// Watches the signed-in user id so switching accounts reloads cleanly.
final ownedListingsProvider = FutureProvider<List<OwnedListing>>((ref) async {
  final userId = ref.watch(authControllerProvider.select((user) => user.id));
  final auth = ref.read(authControllerProvider.notifier);
  if (userId.isEmpty || !auth.isConnected) return const [];
  return auth.authenticated((account) async {
    final owned = OwnerListingRepository(account);
    final homes = <OwnedListing>[];
    String? cursor;
    do {
      final page = await owned.list(cursor: cursor);
      homes.addAll(page.items);
      cursor = page.nextCursor;
    } while (cursor != null && homes.length < 200);
    return homes;
  });
});

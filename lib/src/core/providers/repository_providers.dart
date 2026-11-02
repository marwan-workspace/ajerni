import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/listing_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/admin_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/deal_repository.dart';

final listingRepositoryProvider = Provider<ListingRepository>((ref) => MockListingRepository());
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
final notificationsProvider = FutureProvider((ref) => ref.read(notificationRepositoryProvider).getNotifications());
final reportsProvider = FutureProvider((ref) => ref.read(adminRepositoryProvider).getReports());
final myListingsProvider = FutureProvider.family(
  (ref, String ownerId) => ref.read(listingRepositoryProvider).getListingsByOwner(ownerId),
);

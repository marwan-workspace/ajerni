import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/connected_inbox.dart';
import 'auth_controller.dart';
import 'rental_journey_providers.dart';
import 'repository_providers.dart';

/// Unread notices as id -> kind.
final _unreadProvider = FutureProvider.autoDispose<Map<String, String>>((ref) async {
  final auth = ref.read(authControllerProvider.notifier);
  final user = ref.watch(authControllerProvider);
  if (!auth.isConnected || user.role == UserRole.guest) return const {};
  try {
    final page = await auth.authenticated((account) => PrivateInboxRepository(account).list(unreadOnly: true));
    return {for (final notice in page.items) notice.id: notice.kind};
  } catch (_) {
    return const {};
  }
});

/// True when the signed-in account has at least one unread backend
/// notification. Mock mode and signed-out users report false.
final inboxHasUnreadProvider = Provider.autoDispose<AsyncValue<bool>>(
  (ref) => ref.watch(_unreadProvider).whenData((unread) => unread.isNotEmpty),
);

/// The dot on the Messages tab: an unread message. Mock mode keeps the
/// design's dot.
final messagesHaveUnreadProvider = Provider.autoDispose<bool>((ref) {
  ref.watch(authControllerProvider.select((user) => user.id));
  if (!ref.read(authControllerProvider.notifier).isConnected) return true;
  return ref.watch(_unreadProvider).valueOrNull?.containsValue('message_received') ?? false;
});

/// Asks the backend again, for example after the inbox or a tab was opened.
void refreshUnread(WidgetRef ref) => ref.invalidate(_unreadProvider);

/// Each new notice means the other person did something, so the lists of
/// offers, contracts and own homes are read again too.
void followNews(WidgetRef ref) => ref.listen(_unreadProvider, (previous, next) {
  final before = previous?.valueOrNull;
  final now = next.valueOrNull;
  if (before != null && now != null && now.keys.any((id) => !before.containsKey(id))) refreshJourney(ref);
});

void refreshJourney(WidgetRef ref) {
  ref.invalidate(rentalOffersProvider);
  ref.invalidate(rentalContractsProvider);
  ref.invalidate(ownedListingsProvider);
}

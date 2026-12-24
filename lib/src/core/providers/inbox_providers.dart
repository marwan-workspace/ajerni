import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/connected_inbox.dart';
import 'auth_controller.dart';

final _unreadKindsProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  final auth = ref.read(authControllerProvider.notifier);
  final user = ref.watch(authControllerProvider);
  if (!auth.isConnected || user.role == UserRole.guest) return const {};
  try {
    final page = await auth.authenticated((account) => PrivateInboxRepository(account).list(unreadOnly: true));
    return {for (final notice in page.items) notice.kind};
  } catch (_) {
    return const {};
  }
});

/// True when the signed-in account has at least one unread backend
/// notification. Mock mode and signed-out users report false.
final inboxHasUnreadProvider = Provider.autoDispose<AsyncValue<bool>>(
  (ref) => ref.watch(_unreadKindsProvider).whenData((kinds) => kinds.isNotEmpty),
);

/// The dot on the Messages tab: an unread message. Mock mode keeps the
/// design's dot.
final messagesHaveUnreadProvider = Provider.autoDispose<bool>((ref) {
  ref.watch(authControllerProvider.select((user) => user.id));
  if (!ref.read(authControllerProvider.notifier).isConnected) return true;
  return ref.watch(_unreadKindsProvider).valueOrNull?.contains('message_received') ?? false;
});

/// Asks the backend again, for example after the inbox or a tab was opened.
void refreshUnread(WidgetRef ref) => ref.invalidate(_unreadKindsProvider);

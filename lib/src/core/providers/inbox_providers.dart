import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_user.dart';
import '../../data/repositories/marketplace_inbox_repository.dart';
import 'auth_controller.dart';

/// True when the signed-in account has at least one unread backend
/// notification. Mock mode and signed-out users report false.
final inboxHasUnreadProvider = FutureProvider.autoDispose<bool>((ref) async {
  final auth = ref.read(authControllerProvider.notifier);
  final user = ref.watch(authControllerProvider);
  if (!auth.isConnected || user.role == UserRole.guest) return false;
  try {
    final page = await auth.authenticated((account) => PrivateInboxRepository(account).list(unreadOnly: true));
    return page.items.isNotEmpty;
  } catch (_) {
    return false;
  }
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/app_notification.dart';
import '../../data/repositories/notification_repository.dart';
import 'repository_providers.dart';

class NotificationsController extends StateNotifier<List<AppNotification>> {
  final NotificationRepository _repo;
  NotificationsController(this._repo) : super([]) {
    _load();
  }

  Future<void> _load() async {
    state = await _repo.getNotifications();
  }

  Future<void> markAllRead() async {
    await _repo.markAllRead();
    await _load();
  }

  Future<void> markRead(String id) async {
    await _repo.markRead(id);
    await _load();
  }
}

final notificationsControllerProvider =
    StateNotifierProvider<NotificationsController, List<AppNotification>>(
  (ref) => NotificationsController(ref.read(notificationRepositoryProvider)),
);

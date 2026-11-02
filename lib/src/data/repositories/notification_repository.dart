import '../models/app_notification.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> getNotifications();
  Future<void> markAllRead();
  Future<void> markRead(String id);
}

class MockNotificationRepository implements NotificationRepository {
  final List<AppNotification> _items = [
    AppNotification(
      id: 'n1',
      titleEn: 'Counter-offer received',
      titleAr: 'تم استلام عرض مضاد',
      bodyEn: 'Ahmad Khaled proposed 340 JOD/month for Jubeiha.',
      bodyAr: 'اقترح أحمد خالد 340 دينار/شهرياً لشقة الجبيهة.',
      time: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    AppNotification(
      id: 'n2',
      titleEn: 'Identity verified',
      titleAr: 'تم التحقق من الهوية',
      bodyEn: 'Your identity check is complete.',
      bodyAr: 'اكتمل التحقق من هويتك.',
      time: DateTime.now().subtract(const Duration(days: 1)),
      read: true,
    ),
    AppNotification(
      id: 'n3',
      titleEn: 'Rent reminder',
      titleAr: 'تذكير بالإيجار',
      bodyEn: 'Your next payment is due on the 1st.',
      bodyAr: 'دفعتك القادمة مستحقة في الأول من الشهر.',
      time: DateTime.now().subtract(const Duration(days: 3)),
      read: true,
    ),
  ];

  @override
  Future<List<AppNotification>> getNotifications() async => List.unmodifiable(_items);

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(read: true);
    }
  }

  @override
  Future<void> markRead(String id) async {
    final idx = _items.indexWhere((n) => n.id == id);
    if (idx != -1) _items[idx] = _items[idx].copyWith(read: true);
  }
}

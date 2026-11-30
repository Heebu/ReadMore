import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/mock/mock_data.dart';
import '../data/services/news_repository.dart';
import '../data/services/notification_service.dart';
import 'safe_change_notifier.dart';

/// Provider ViewModel coordinating in-app & OS local notifications and deep-link dispatch.
class NotificationsViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final NotificationService _notificationService;

  List<AppNotification> _notifications = List.of(MobileMockData.notifications);
  bool _hasUnread = true;

  NotificationsViewModel({
    required this._repository,
    NotificationService? notificationService,
  }) : _notificationService = notificationService ?? NotificationService();

  List<AppNotification> get notifications => _notifications;
  bool get hasUnread => _hasUnread && _notifications.any((n) => !n.isRead);
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> syncNotifications() async {
    final loaded = await _repository.fetchNotificationsAsync();
    if (loaded.isNotEmpty) {
      _notifications = loaded;
      _hasUnread = loaded.any((n) => !n.isRead);
      notifyListeners();
    }
  }

  Future<bool> enableSystemPushAlerts() =>
      _notificationService.requestPermissions();

  Future<void> pushBreakingAlert(AppNotification notification) async {
    _notifications = [notification, ..._notifications];
    _hasUnread = true;
    notifyListeners();
    await _notificationService.showDispatchNotification(notification);
  }

  Future<void> markAsRead(String id) async {
    _notifications = _notifications.map((n) {
      if (n.id != id) return n;
      return AppNotification(
        id: n.id,
        title: n.title,
        timeAgo: n.timeAgo,
        isBreaking: n.isBreaking,
        isRead: true,
        articleId: n.articleId,
      );
    }).toList();
    _hasUnread = _notifications.any((n) => !n.isRead);
    notifyListeners();
    await _repository.markNotificationReadAsync(id);
  }

  Future<void> markAllAsRead() async {
    final unread = _notifications.where((n) => !n.isRead).toList();
    _notifications = _notifications
        .map((n) => AppNotification(
              id: n.id,
              title: n.title,
              timeAgo: n.timeAgo,
              isBreaking: n.isBreaking,
              isRead: true,
              articleId: n.articleId,
            ))
        .toList();
    _hasUnread = false;
    notifyListeners();
    for (final n in unread) {
      await _repository.markNotificationReadAsync(n.id);
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/services/news_repository.dart';
import '../data/services/notification_service.dart';
import 'safe_change_notifier.dart';

/// Provider ViewModel coordinating in-app & OS local notifications and deep-link dispatch.
///
/// Signed-in readers get per-account read state from the backend
/// (`GET /api/notifications` returns `isRead`; `POST /api/notifications`
/// with `{"id"}` or `{"all": true}` marks read). Guests keep a local-only
/// read state for this session.
class NotificationsViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final NotificationService _notificationService;

  List<AppNotification> _notifications = const [];
  final Set<String> _locallyReadIds = {};
  bool _hasUnread = true;

  NotificationsViewModel({
    required this._repository,
    NotificationService? notificationService,
  }) : _notificationService = notificationService ?? NotificationService() {
    // Real cached alerts, or the fictional sample alerts in sample mode only.
    _notifications = List.of(_repository.getFallbackNotifications());
  }

  bool get _isSignedIn =>
      _repository.authToken != null && _repository.authToken!.isNotEmpty;

  List<AppNotification> get notifications => _notifications;
  bool get hasUnread => _hasUnread && _notifications.any((n) => !n.isRead);
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> syncNotifications() async {
    final loaded = await _repository.fetchNotificationsAsync();
    _notifications = _isSignedIn
        ? loaded
        : loaded
            .map((n) => _locallyReadIds.contains(n.id)
                ? n.copyWith(isRead: true)
                : n)
            .toList();
    _hasUnread = _notifications.any((n) => !n.isRead);
    notifyListeners();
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
    _notifications = _notifications
        .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
        .toList();
    _hasUnread = _notifications.any((n) => !n.isRead);
    notifyListeners();
    if (_isSignedIn) {
      await _repository.markNotificationReadAsync(id);
    } else {
      _locallyReadIds.add(id);
    }
  }

  Future<void> markAllAsRead() async {
    _notifications =
        _notifications.map((n) => n.copyWith(isRead: true)).toList();
    _hasUnread = false;
    notifyListeners();
    if (_isSignedIn) {
      await _repository.markAllNotificationsReadAsync();
    } else {
      _locallyReadIds.addAll(_notifications.map((n) => n.id));
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:news_models/news_models.dart';
import 'deep_link_service.dart';

/// Cross-platform local breaking dispatch & morning briefing notification service.
///
/// Clicking any notification passes its `readmore://article/<id>` payload to
/// [onNotificationTap] so the user lands directly inside the Reader.
class NotificationService {
  static const String _breakingChannelId = 'readmore_breaking_dispatches';
  static const String _breakingChannelName = 'Breaking News Dispatches';
  static const String _breakingChannelDesc =
      'Urgent real-time broadsheet alerts and curated dispatches.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String payload)? _onNotificationTap;

  NotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  bool get isInitialized => _initialized;

  Future<void> init({
    required void Function(String payload) onNotificationTap,
  }) async {
    _onNotificationTap = onNotificationTap;
    if (_initialized) return;

    try {
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const linuxSettings =
          LinuxInitializationSettings(defaultActionName: 'Open Dispatch');
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) {
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            _onNotificationTap?.call(payload);
          }
        },
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _onNotificationTap?.call(launchPayload);
      }

      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<bool> requestPermissions() async {
    if (!_initialized) return false;
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();

      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final iosGranted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );

      return granted ?? iosGranted ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Issues a system alert for a ReadMore dispatch notification with deep-link payload.
  Future<void> showDispatchNotification(AppNotification notification) async {
    final payload = notification.articleId != null &&
            notification.articleId!.isNotEmpty
        ? DeepLinkService.articleCustomUri(notification.articleId!)
        : 'readmore://archive';

    if (!_initialized) return;

    try {
      const androidDetails = AndroidNotificationDetails(
        _breakingChannelId,
        _breakingChannelName,
        channelDescription: _breakingChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _plugin.show(
        id: notification.id.hashCode & 0x7fffffff,
        title: notification.isBreaking
            ? 'ReadMore • Breaking Dispatch'
            : 'ReadMore • Intelligence Alert',
        body: notification.title,
        notificationDetails: details,
        payload: payload,
      );
    } catch (_) {}
  }

  /// Triggers a simulated tap payload (useful for verification & manual QA).
  void simulateNotificationTap(String articleId) {
    final payload = DeepLinkService.articleCustomUri(articleId);
    _onNotificationTap?.call(payload);
  }
}

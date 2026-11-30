import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/notifications_viewmodel.dart';

/// Dispatch notification tray with OS push alert trigger and exact-article deep-link navigation.
class NotificationsSheet extends StatelessWidget {
  final void Function(String articleId) onOpenArticleId;

  const NotificationsSheet({
    required this.onOpenArticleId,
    super.key,
  });

  static Future<void> show(
    BuildContext context, {
    required void Function(String articleId) onOpenArticleId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationsSheet(onOpenArticleId: onOpenArticleId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final notifsVm = context.watch<NotificationsViewModel>();
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Material(
      color: AppColors.paper(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
        side: BorderSide(color: ink, width: 1.5),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 18.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'DISPATCH BULLETINS (${notifsVm.unreadCount} UNREAD)',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13.5),
                    color: ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: notifsVm.markAllAsRead,
                child: Text(
                  'MARK ALL READ',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(9, 11.5),
                    color: subInk,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: ink),
              ),
            ],
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              side: BorderSide(color: AppColors.rule(isDark)),
            ),
            onPressed: () async {
              await notifsVm.enableSystemPushAlerts();
              await notifsVm.pushBreakingAlert(
                AppNotification(
                  id: 'notif-live-${DateTime.now().millisecondsSinceEpoch}',
                  title:
                      'WIRE FLASH: Historic Renewable Supergrid Accord signed by 195 nations.',
                  timeAgo: 'Just now',
                  isBreaking: true,
                  articleId: 'seed-top-1',
                ),
              );
            },
            icon: const Icon(Icons.notifications_active_outlined, size: 17),
            label: Text(
              'ENABLE & SEND TEST SYSTEM PUSH ALERT',
              style: AppTypography.deskLabel(
                fontSize: 9.5.sp.clamp(9, 11.5),
                color: ink,
              ),
            ),
          ),
          SizedBox(height: 10.h),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: notifsVm.notifications.length,
              separatorBuilder: (_, _) =>
                  Divider(color: AppColors.rule(isDark)),
              itemBuilder: (context, index) {
                final item = notifsVm.notifications[index];
                return ListTile(
                  contentPadding: EdgeInsets.symmetric(vertical: 4.h),
                  leading: Icon(
                    item.isBreaking ? Icons.bolt : Icons.article_outlined,
                    color: item.isRead ? subInk : ink,
                  ),
                  title: Text(
                    item.title,
                    style: AppTypography.editorialBody(
                      fontSize: 14.sp.clamp(13, 16),
                      fontWeight:
                          item.isRead ? FontWeight.w400 : FontWeight.w700,
                      color: ink,
                      height: 1.35,
                    ),
                  ),
                  subtitle: Text(
                    '${item.timeAgo} • Tap to flip directly to dispatch',
                    style: AppTypography.uiSans(
                      fontSize: 10.5.sp.clamp(10, 12.5),
                      color: subInk,
                    ),
                  ),
                  onTap: () {
                    notifsVm.markAsRead(item.id);
                    Navigator.of(context).pop();
                    if (item.articleId.isNotEmpty) {
                      onOpenArticleId(item.articleId);
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    );
  }
}

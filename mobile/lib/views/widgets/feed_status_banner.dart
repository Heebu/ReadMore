import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Honest data-status strip under the masthead:
/// - "Sample content — not real news" while the fictional sample catalog is
///   shown (debug/demo sample mode only);
/// - an offline/error notice with a Retry action when the backend can't be
///   reached (real articles already loaded stay on screen).
class FeedStatusBanner extends StatelessWidget {
  const FeedStatusBanner({super.key});

  static const String sampleLabel = 'Sample content — not real news';

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<NewsFeedViewModel>();
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;

    if (feed.isShowingSampleData) {
      return Container(
        key: const ValueKey('sample-content-banner'),
        width: double.infinity,
        color: const Color(0xFFFFE08A),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
        child: Row(
          children: [
            const Icon(Icons.science_outlined,
                size: 16, color: AppColors.inkBlack),
            SizedBox(width: 6.w),
            Expanded(
              child: Text(
                sampleLabel,
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9.5, 12),
                  color: AppColors.inkBlack,
                ),
              ),
            ),
            if (!feed.isSyncing)
              TextButton(
                onPressed: () => feed.retry(userTopics: auth.followedTopics),
                child: Text(
                  'RETRY LIVE',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(9, 11.5),
                    color: AppColors.inkBlack,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final message = feed.offlineMessage;
    if (message == null) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('offline-banner'),
      width: double.infinity,
      color: AppColors.ribbonBg(isDark),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
      child: Row(
        children: [
          Icon(Icons.cloud_off_outlined,
              size: 16, color: AppColors.ink(isDark)),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              message,
              style: AppTypography.uiSans(
                fontSize: 11.sp.clamp(10, 13),
                color: AppColors.ink(isDark),
              ),
            ),
          ),
          TextButton(
            onPressed: feed.isSyncing
                ? null
                : () => feed.retry(userTopics: auth.followedTopics),
            child: Text(
              feed.isSyncing ? 'RETRYING…' : 'RETRY',
              style: AppTypography.deskLabel(
                fontSize: 9.5.sp.clamp(9, 11.5),
                color: AppColors.ink(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

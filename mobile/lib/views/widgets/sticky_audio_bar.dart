import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Docked Morning Intelligence Briefing bar pinned cleanly above mobile navigation.
class StickyAudioBar extends StatelessWidget {
  const StickyAudioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    if (!feed.showBottomBriefing) return const SizedBox.shrink();

    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.ribbonBg(isDark),
        border: Border(
          top: BorderSide(color: ink, width: 1.5),
          bottom: BorderSide(color: AppColors.rule(isDark)),
        ),
      ),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      child: Row(
        children: [
          InkWell(
            onTap: feed.toggleBriefingPlayback,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 32.w.clamp(28, 38),
              height: 32.w.clamp(28, 38),
              decoration: BoxDecoration(
                color: ink,
                shape: BoxShape.circle,
              ),
              child: Icon(
                feed.isBriefingPlaying ? Icons.pause : Icons.play_arrow,
                size: 18.sp.clamp(16, 22),
                color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
              ),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'MORNING INTELLIGENCE BRIEFING',
                  style: AppTypography.deskLabel(
                    fontSize: 10.sp.clamp(9, 12),
                    color: ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    Text(
                      '${feed.briefingElapsedFormatted} / ${feed.briefingTotalFormatted}',
                      style: AppTypography.uiSans(
                        fontSize: 10.sp.clamp(9, 12),
                        color: subInk,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(1),
                        child: LinearProgressIndicator(
                          value: feed.briefingProgress,
                          minHeight: 3,
                          backgroundColor: AppColors.rule(isDark),
                          valueColor: AlwaysStoppedAnimation<Color>(ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: feed.dismissBriefingBar,
            icon: Icon(Icons.close, size: 18.sp.clamp(16, 22), color: subInk),
            tooltip: 'Close briefing bar',
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/time_formatter.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../../viewmodels/notifications_viewmodel.dart';

/// Broadsheet masthead nameplate matching web's folio ribbon, Blackletter monogram,
/// Cinzel nameplate, Noir theme toggle, Notifications bell, and Sign-In/User pill.
class MastheadHeader extends StatelessWidget {
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenEdition;
  final VoidCallback onOpenAuth;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenSubscription;

  const MastheadHeader({
    required this.onOpenNotifications,
    required this.onOpenEdition,
    required this.onOpenAuth,
    required this.onOpenSearch,
    required this.onOpenSubscription,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final feed = context.watch<NewsFeedViewModel>();
    final notifs = context.watch<NotificationsViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final weather = feed.currentWeather;

    return Container(
      color: AppColors.surfaceBg(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Utility Folio Tape
          Container(
            color: AppColors.ribbonBg(isDark),
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
            child: Wrap(
              spacing: 8.w,
              runSpacing: 4.h,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'VOL. CXLII No. 59,820 ✦ ${feed.selectedCity.toUpperCase()}, ${formatMastheadDate(DateTime.now())}${weather != null ? ' · ${weather.temperatureC.toStringAsFixed(0)}°C' : ''}',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(8.5, 11),
                    color: subInk,
                  ),
                ),
                InkWell(
                  onTap: onOpenEdition,
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: AppColors.paperBg(isDark),
                      border: Border.all(color: ink),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                    child: Text(
                      '[ ${feed.selectedEdition.toUpperCase()} EDITION · FIVE CENTS ]',
                      style: AppTypography.deskLabel(
                        fontSize: 8.5.sp.clamp(8, 10.5),
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main Broadsheet Masthead Nameplate + Action Controls
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Row(
              children: [
                // Blackletter "R" Seal + Cinzel ReadMore Nameplate
                Container(
                  width: 36.w.clamp(32, 44),
                  height: 36.w.clamp(32, 44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                  child: Text(
                    'R',
                    style: AppTypography.blackletterSeal(
                      fontSize: 22.sp.clamp(20, 26),
                      color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ReadMore',
                        style: AppTypography.masthead(
                          fontSize: 21.sp.clamp(18, 26),
                          color: ink,
                        ),
                      ),
                      Text(
                        '✦ THE CHRONICLE OF GLOBAL DISPATCHES',
                        style: AppTypography.deskLabel(
                          fontSize: 8.sp.clamp(7.5, 10),
                          color: subInk,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Quick Actions: Search, Notifications, Noir Toggle, Sign In / Avatar
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onOpenSearch,
                  icon: Icon(Icons.search, size: 20.sp.clamp(18, 24), color: ink),
                  tooltip: 'Search Archive',
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onOpenNotifications,
                      icon: Icon(
                        Icons.notifications_none,
                        size: 20.sp.clamp(18, 24),
                        color: ink,
                      ),
                      tooltip: 'Notifications',
                    ),
                    if (notifs.hasUnread)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: ink,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.surfaceBg(isDark),
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                InkWell(
                  onTap: auth.toggleDarkMode,
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.rule(isDark)),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                    child: Text(
                      isDark ? '☀' : '☾',
                      style: TextStyle(fontSize: 12.sp.clamp(11, 14), color: ink),
                    ),
                  ),
                ),
                SizedBox(width: 6.w),
                if (auth.isAuthenticated)
                  InkWell(
                    onTap: () => feed.selectTab(4),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                      child: Text(
                        auth.isPro
                            ? '${auth.firstNameInitial} PRO ✦'
                            : auth.firstNameInitial,
                        style: AppTypography.deskLabel(
                          fontSize: 10.sp.clamp(9, 12),
                          color: isDark
                              ? AppColors.inkBlack
                              : AppColors.paperWhite,
                        ),
                      ),
                    ),
                  )
                else
                  InkWell(
                    onTap: onOpenAuth,
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                      child: Text(
                        'SIGN IN',
                        style: AppTypography.deskLabel(
                          fontSize: 9.5.sp.clamp(9, 11.5),
                          color: isDark
                              ? AppColors.inkBlack
                              : AppColors.paperWhite,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Engraved Broadsheet Double Rule
          Container(height: 1.5, color: ink),
          SizedBox(height: 2),
          Container(height: 0.7, color: ink),
        ],
      ),
    );
  }
}

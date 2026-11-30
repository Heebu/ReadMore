import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/mock/mock_data.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Editorial Intelligence Interests tuner updating both Guest storage and Subscriber preferences.
class InterestsSheet extends StatelessWidget {
  const InterestsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const InterestsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border(top: BorderSide(color: ink, width: 2)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
      ),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TUNE CURATED INTELLIGENCE',
                style: AppTypography.deskLabel(
                  fontSize: 11.5.sp.clamp(11, 14),
                  color: ink,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: ink),
              ),
            ],
          ),
          Text(
            'Select topics that calibrate your For You dispatch column.',
            style: AppTypography.uiSans(
              fontSize: 12.sp.clamp(11, 14),
              color: subInk,
            ),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: MobileMockData.allAvailableInterests.map((topic) {
              final active = auth.followedTopics.contains(topic);
              return FilterChip(
                selected: active,
                selectedColor: ink,
                backgroundColor: AppColors.paperSecondary(isDark),
                checkmarkColor:
                    isDark ? AppColors.inkBlack : AppColors.paperWhite,
                label: Text(
                  topic,
                  style: AppTypography.deskLabel(
                    fontSize: 10.5.sp.clamp(9.5, 12.5),
                    color: active
                        ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                        : ink,
                  ),
                ),
                onSelected: (_) => auth.toggleFollowedTopic(topic),
              );
            }).toList(),
          ),
          SizedBox(height: 16.h),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ink,
              foregroundColor:
                  isDark ? AppColors.inkBlack : AppColors.paperWhite,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'DONE',
              style: AppTypography.deskLabel(
                fontSize: 11.sp.clamp(10, 13),
                color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

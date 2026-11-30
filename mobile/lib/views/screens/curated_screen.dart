import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../widgets/broadsheet_article_card.dart';
import 'front_page_screen.dart';

/// Curated "For You" dispatch feed calibrated by user interests and reading dwell telemetry.
class CuratedScreen extends StatelessWidget {
  final OpenArticleCallback onOpenArticle;
  final VoidCallback onTuneInterests;

  const CuratedScreen({
    required this.onOpenArticle,
    required this.onTuneInterests,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final items = feed.forYouArticles;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: AppColors.paper(isDark),
            border: Border.all(color: ink, width: 1.2),
            borderRadius: BorderRadius.circular(2.r),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '❖ CURATED FOR ${auth.currentUser.displayName.toUpperCase()}',
                    style: AppTypography.deskLabel(
                      fontSize: 10.sp.clamp(9, 12),
                      color: ink,
                    ),
                  ),
                  TextButton(
                    onPressed: onTuneInterests,
                    child: Text(
                      'TUNE TOPICS →',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: ink,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                'Algorithmic broadsheet digest calibrated from ${auth.followedTopics.length} active intelligence desks.',
                style: AppTypography.editorialBody(
                  fontSize: 14.sp.clamp(13, 16),
                  color: subInk,
                ),
              ),
              SizedBox(height: 8.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: auth.followedTopics.map((topic) {
                  return Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: AppColors.ribbonBg(isDark),
                      border: Border.all(color: AppColors.rule(isDark)),
                    ),
                    child: Text(
                      topic.toUpperCase(),
                      style: AppTypography.deskLabel(
                        fontSize: 9.sp.clamp(8.5, 11),
                        color: ink,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),
        ...items.map((article) => Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: BroadsheetArticleCard(
                article: article,
                onTap: () => onOpenArticle(article, deck: items),
              ),
            )),
      ],
    );
  }
}

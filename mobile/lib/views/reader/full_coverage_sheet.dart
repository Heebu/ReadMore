import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/time_formatter.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Multi-source Full Coverage deep-dive modal showing chronological timeline and perspectives.
class FullCoverageSheet extends StatelessWidget {
  final void Function(Article article) onOpenArticle;

  const FullCoverageSheet({required this.onOpenArticle, super.key});

  static Future<void> show(
    BuildContext context, {
    required void Function(Article article) onOpenArticle,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FullCoverageSheet(onOpenArticle: onOpenArticle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final cluster = feed.fullCoverageCluster;
    final timeline = feed.clusterTimeline;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    if (cluster == null) {
      return Material(
        color: AppColors.paper(isDark),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Text(
            'Full coverage is unavailable right now.',
            style: AppTypography.uiSans(
              fontSize: 13.sp.clamp(12, 15),
              color: subInk,
            ),
          ),
        ),
      );
    }

    final allInCluster = <Article>[
      cluster.primaryArticle,
      ...cluster.alternativePerspectives,
    ];

    return Material(
      color: AppColors.paper(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6.r)),
        side: BorderSide(color: ink, width: 1.5),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '❖ FULL COVERAGE DEEP DIVE',
                  style: AppTypography.deskLabel(
                    fontSize: 11.sp.clamp(10, 13),
                    color: ink,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: ink),
              ),
            ],
          ),
          Text(
            cluster.topicHeadline,
            style: AppTypography.displayHeadline(
              fontSize: 20.sp.clamp(18, 24),
              color: ink,
            ),
          ),
          SizedBox(height: 10.h),
          Divider(color: AppColors.rule(isDark)),
          Expanded(
            child: ListView(
              children: [
                if (timeline.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  Text(
                    'CHRONOLOGICAL TIMELINE',
                    style: AppTypography.deskLabel(
                      fontSize: 10.sp.clamp(9, 12),
                      color: subInk,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  ...timeline.map((event) => Padding(
                        padding: EdgeInsets.only(bottom: 8.h),
                        child: Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: AppColors.paperSecondary(isDark),
                            border: Border(
                              left: BorderSide(color: ink, width: 2.5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${event.time} • ${event.sourceName.toUpperCase()}',
                                style: AppTypography.deskLabel(
                                  fontSize: 9.sp.clamp(8.5, 11),
                                  color: subInk,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                event.title,
                                style: AppTypography.displayHeadline(
                                  fontSize: 14.sp.clamp(13, 17),
                                  color: ink,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                event.summary,
                                style: AppTypography.editorialBody(
                                  fontSize: 12.5.sp.clamp(11.5, 14.5),
                                  color: subInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )),
                  SizedBox(height: 8.h),
                ],
                Text(
                  'SYNTHESIZED PERSPECTIVES (${allInCluster.length})',
                  style: AppTypography.deskLabel(
                    fontSize: 10.sp.clamp(9, 12),
                    color: subInk,
                  ),
                ),
                SizedBox(height: 6.h),
                ...allInCluster.map((article) => ListTile(
                      contentPadding: EdgeInsets.symmetric(vertical: 4.h),
                      title: Text(
                        article.title,
                        style: AppTypography.displayHeadline(
                          fontSize: 15.sp.clamp(14, 18),
                          color: ink,
                        ),
                      ),
                      subtitle: Text(
                        '${article.source.name} • ${formatRelativeTime(article.publishedAt)}',
                        style: AppTypography.uiSans(
                          fontSize: 11.sp.clamp(10, 13),
                          color: subInk,
                        ),
                      ),
                      trailing: Icon(Icons.menu_book_outlined, color: ink),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenArticle(article);
                      },
                    )),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/time_formatter.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';

/// Lead broadsheet spotlight card featuring headline serif, editorial deck,
/// Save/Later pills, and "READ DISPATCH →" cue.
class HeroSpotlightBroadsheetCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTapRead;

  const HeroSpotlightBroadsheetCard({
    required this.article,
    required this.onTapRead,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final bookmarked = auth.isBookmarked(article.id);
    final queued = auth.isReadLater(article.id);

    return InkWell(
      onTap: onTapRead,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.paper(isDark),
          border: Border.all(color: ink, width: 1.2),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (article.imageUrl != null && article.imageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(1.r)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    article.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: AppColors.ribbonBg(isDark),
                      alignment: Alignment.center,
                      child: Icon(Icons.newspaper, size: 36, color: subInk),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 7.w, vertical: 3.h),
                          color: ink,
                          child: Text(
                            '✦ SPECIAL DISPATCH',
                            style: AppTypography.deskLabel(
                              fontSize: 9.sp.clamp(8.5, 11),
                              color: isDark
                                  ? AppColors.inkBlack
                                  : AppColors.paperWhite,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        child: Text(
                          '⚡ ${article.readTimeMinutes}m · ${article.source.name}',
                          style: AppTypography.deskLabel(
                            fontSize: 10.sp.clamp(9, 12),
                            color: subInk,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    article.title,
                    style: AppTypography.displayHeadline(
                      fontSize: 22.sp.clamp(19, 28),
                      color: ink,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    article.summary,
                    style: AppTypography.editorialBody(
                      fontSize: 14.5.sp.clamp(13.5, 17),
                      color: subInk,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Divider(color: AppColors.rule(isDark)),
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 6.h,
                        children: [
                          _MiniActionChip(
                            icon: bookmarked
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                            label: bookmarked ? 'Saved' : 'Save',
                            isDark: isDark,
                            onTap: () => auth.toggleBookmark(article.id),
                          ),
                          _MiniActionChip(
                            icon: Icons.hourglass_bottom,
                            label: queued ? 'In Queue' : 'Later',
                            isDark: isDark,
                            onTap: () => auth.toggleReadLater(article.id),
                          ),
                        ],
                      ),
                      Text(
                        'OPEN PAGE →',
                        style: AppTypography.deskLabel(
                          fontSize: 10.sp.clamp(9.5, 12),
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Multi-perspective Full Coverage preview block matching web's dossier strip.
class FullCoverageBroadsheetBlock extends StatelessWidget {
  final void Function(Article article) onOpenArticle;
  final VoidCallback onOpenFullDossier;

  const FullCoverageBroadsheetBlock({
    required this.onOpenArticle,
    required this.onOpenFullDossier,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final cluster = feed.fullCoverageCluster;
    if (cluster == null) return const SizedBox.shrink();
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF15161C) : const Color(0xFFEFECE4),
        border: Border.all(color: AppColors.rule(isDark)),
        borderRadius: BorderRadius.circular(2.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8.w,
            runSpacing: 4.h,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                '❖ FULL COVERAGE DOSSIER',
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: ink,
                ),
              ),
              InkWell(
                onTap: onOpenFullDossier,
                child: Text(
                  'VIEW ALL ${1 + cluster.alternativePerspectives.length} PERSPECTIVES →',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(9, 11.5),
                    color: ink,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            cluster.topicHeadline,
            style: AppTypography.displayHeadline(
              fontSize: 17.sp.clamp(15, 20),
              color: ink,
            ),
          ),
          SizedBox(height: 8.h),
          ...cluster.alternativePerspectives.take(3).map((persp) {
            return InkWell(
              onTap: () => onOpenArticle(persp),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${persp.source.name.toUpperCase()} • ${formatRelativeTime(persp.publishedAt)}',
                      style: AppTypography.deskLabel(
                        fontSize: 9.sp.clamp(8.5, 10.5),
                        color: subInk,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      persp.title,
                      style: AppTypography.editorialBody(
                        fontSize: 13.5.sp.clamp(12.5, 15.5),
                        fontWeight: FontWeight.w600,
                        color: ink,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// Standard broadsheet column article card.
class BroadsheetArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;

  const BroadsheetArticleCard({
    required this.article,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final bookmarked = auth.isBookmarked(article.id);
    final queued = auth.isReadLater(article.id);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.paper(isDark),
          border: Border.all(color: AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '[ ${article.category.toUpperCase()} ]',
                    style: AppTypography.deskLabel(
                      fontSize: 9.sp.clamp(8.5, 11),
                      color: subInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    '⚡ ${article.readTimeMinutes}m · ${formatRelativeTime(article.publishedAt)}',
                    style: AppTypography.uiSans(
                      fontSize: 10.sp.clamp(9.5, 12),
                      color: AppColors.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6.h),
            Text(
              article.source.name,
              style: AppTypography.deskLabel(
                fontSize: 10.sp.clamp(9, 12),
                color: ink,
              ),
            ),
            SizedBox(height: 4.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article.title,
                        style: AppTypography.displayHeadline(
                          fontSize: 17.sp.clamp(15.5, 20),
                          color: ink,
                        ),
                      ),
                      SizedBox(height: 5.h),
                      Text(
                        article.summary,
                        style: AppTypography.editorialBody(
                          fontSize: 13.5.sp.clamp(12.5, 15.5),
                          color: subInk,
                          height: 1.45,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (article.imageUrl != null &&
                    article.imageUrl!.isNotEmpty) ...[
                  SizedBox(width: 10.w),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2.r),
                    child: SizedBox(
                      width: 82.w.clamp(72, 108),
                      height: 82.w.clamp(72, 108),
                      child: Image.network(
                        article.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.ribbonBg(isDark),
                          child: Icon(Icons.article_outlined, color: subInk),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: 10.h),
            Divider(color: AppColors.rule(isDark)),
            SizedBox(height: 6.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8.w,
                  runSpacing: 6.h,
                  children: [
                    _MiniActionChip(
                      icon: bookmarked ? Icons.bookmark : Icons.bookmark_border,
                      label: bookmarked ? 'Saved' : 'Save',
                      isDark: isDark,
                      onTap: () => auth.toggleBookmark(article.id),
                    ),
                    _MiniActionChip(
                      icon: Icons.hourglass_bottom,
                      label: queued ? 'Queued' : 'Later',
                      isDark: isDark,
                      onTap: () => auth.toggleReadLater(article.id),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_outline,
                        size: 14.sp.clamp(13, 17), color: subInk),
                    SizedBox(width: 4.w),
                    Text(
                      '${article.likeCount}',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: subInk,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final VoidCallback onTap;

  const _MiniActionChip({
    required this.icon,
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(2.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.sp.clamp(12, 16), color: ink),
            SizedBox(width: 4.w),
            Text(
              label,
              style: AppTypography.deskLabel(
                fontSize: 10.sp.clamp(9, 12),
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

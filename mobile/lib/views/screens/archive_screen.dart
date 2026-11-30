import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../widgets/broadsheet_article_card.dart';
import 'front_page_screen.dart';

/// Reader Archive screen organizing Bookmarks, Read Later Queue, and Reading History.
class ArchiveScreen extends StatefulWidget {
  final OpenArticleCallback onOpenArticle;
  final VoidCallback onOpenSignIn;

  const ArchiveScreen({
    required this.onOpenArticle,
    required this.onOpenSignIn,
    super.key,
  });

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  int _segment = 0; // 0: Bookmarks, 1: Read Later, 2: History

  List<Article> _resolveIds(List<String> ids, List<Article> all) {
    final map = {for (final a in all) a.id: a};
    return ids.map((id) => map[id]).whereType<Article>().toList();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    final ids = _segment == 0
        ? auth.bookmarkedIds
        : _segment == 1
            ? auth.readLaterIds
            : auth.readingHistoryIds;
    final items = _resolveIds(ids, feed.articles);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        if (!auth.isAuthenticated) ...[
          Container(
            padding: EdgeInsets.all(12.w),
            margin: EdgeInsets.only(bottom: 10.h),
            decoration: BoxDecoration(
              color: AppColors.ribbonBg(isDark),
              border: Border.all(color: AppColors.rule(isDark)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Guest Archive — Sign in to permanently sync bookmarks & history.',
                    style: AppTypography.uiSans(
                      fontSize: 11.5.sp.clamp(10.5, 13),
                      color: ink,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                TextButton(
                  onPressed: widget.onOpenSignIn,
                  child: Text(
                    'SIGN IN',
                    style: AppTypography.deskLabel(
                      fontSize: 10.sp.clamp(9, 12),
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        Row(
          children: [
            _ArchiveSegmentPill(
              label: 'Bookmarks (${auth.bookmarkedIds.length})',
              selected: _segment == 0,
              isDark: isDark,
              onTap: () => setState(() => _segment = 0),
            ),
            SizedBox(width: 6.w),
            _ArchiveSegmentPill(
              label: 'Later (${auth.readLaterIds.length})',
              selected: _segment == 1,
              isDark: isDark,
              onTap: () => setState(() => _segment = 1),
            ),
            SizedBox(width: 6.w),
            _ArchiveSegmentPill(
              label: 'History (${auth.readingHistoryIds.length})',
              selected: _segment == 2,
              isDark: isDark,
              onTap: () => setState(() => _segment = 2),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        if (items.isEmpty)
          Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: AppColors.rule(isDark)),
            ),
            child: Text(
              _segment == 0
                  ? 'No bookmarks saved yet. Tap Save on any dispatch to archive it.'
                  : _segment == 1
                      ? 'Your Read Later queue is empty.'
                      : 'No dispatches opened in this reading session yet.',
              style: AppTypography.editorialBody(
                fontSize: 14.5.sp.clamp(13.5, 16.5),
                color: subInk,
              ),
            ),
          )
        else
          ...items.map((article) => Padding(
                padding: EdgeInsets.only(bottom: 10.h),
                child: BroadsheetArticleCard(
                  article: article,
                  onTap: () => widget.onOpenArticle(article, deck: items),
                ),
              )),
      ],
    );
  }
}

class _ArchiveSegmentPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ArchiveSegmentPill({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? ink : AppColors.paper(isDark),
            border: Border.all(color: selected ? ink : AppColors.rule(isDark)),
            borderRadius: BorderRadius.circular(2.r),
          ),
          child: Text(
            label.toUpperCase(),
            style: AppTypography.deskLabel(
              fontSize: 9.sp.clamp(8.5, 11),
              color: selected
                  ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                  : ink,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

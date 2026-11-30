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

/// Topics & Search archive screen supporting instant search, hashtag pills, and category jumping.
class ExploreScreen extends StatefulWidget {
  final OpenArticleCallback onOpenArticle;

  const ExploreScreen({required this.onOpenArticle, super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = context.read<NewsFeedViewModel>().searchQuery;
    if (_searchController.text != current && current.isNotEmpty) {
      _searchController.text = current;
      _searchController.selection = TextSelection.collapsed(
        offset: _searchController.text.length,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final results = feed.searchResults;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        TextField(
          controller: _searchController,
          onChanged: feed.setSearchQuery,
          decoration: InputDecoration(
            hintText: 'Search headlines, topics, bureaus...',
            prefixIcon: Icon(Icons.search, color: ink),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: subInk),
                    onPressed: () {
                      _searchController.clear();
                      feed.setSearchQuery('');
                    },
                  )
                : null,
          ),
        ),
        SizedBox(height: 10.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: feed.trendingTags.take(10).map((tag) {
            return ActionChip(
              backgroundColor: AppColors.paper(isDark),
              side: BorderSide(color: AppColors.rule(isDark)),
              label: Text(
                tag,
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: ink,
                ),
              ),
              onPressed: () {
                final clean = tag.replaceFirst('#', '');
                _searchController.text = clean;
                feed.searchByHashtag(tag);
              },
            );
          }).toList(),
        ),
        SizedBox(height: 12.h),
        Text(
          feed.searchQuery.isEmpty
              ? 'ARCHIVE DIRECTORY (${results.length} DISPATCHES)'
              : '${results.length} ${results.length == 1 ? 'STORY' : 'STORIES'} FOUND FOR "${feed.searchQuery.toUpperCase()}"',
          style: AppTypography.deskLabel(
            fontSize: 10.sp.clamp(9, 12),
            color: subInk,
          ),
        ),
        SizedBox(height: 8.h),
        if (results.isEmpty)
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: AppColors.rule(isDark)),
            ),
            child: Text(
              'No matching dispatches in the archive. Try another topic or hashtag.',
              style: AppTypography.editorialBody(
                fontSize: 14.5.sp.clamp(13.5, 16.5),
                color: subInk,
              ),
            ),
          )
        else
          ...results.map((article) => Padding(
                padding: EdgeInsets.only(bottom: 10.h),
                child: BroadsheetArticleCard(
                  article: article,
                  onTap: () => widget.onOpenArticle(article, deck: results),
                ),
              )),
      ],
    );
  }
}

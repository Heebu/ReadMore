import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../widgets/ad_unit_widget.dart';
import '../widgets/broadsheet_article_card.dart';
import '../widgets/market_ticker_ribbon.dart';
import '../widgets/weather_card.dart';

typedef OpenArticleCallback = void Function(Article article, {List<Article>? deck});

/// Primary Broadsheet Front Page combining breaking ticker, 12-category filter bar,
/// Hero Lead Dispatch, Full Coverage cluster, Hybrid AdMob/Manual Ad slots, and tablet sidebar.
class FrontPageScreen extends StatelessWidget {
  final OpenArticleCallback onOpenArticle;
  final VoidCallback onOpenFullCoverage;
  final ValueChanged<String> onSearchTag;
  final VoidCallback onOpenCityTab;

  const FrontPageScreen({
    required this.onOpenArticle,
    required this.onOpenFullCoverage,
    required this.onSearchTag,
    required this.onOpenCityTab,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final feed = context.watch<NewsFeedViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final isTablet = ResponsiveHelper.isTablet(context);

    final articles = feed.filteredArticles;
    final hero = feed.heroArticle;
    final rest = articles.length > 1 ? articles.sublist(1) : const <Article>[];
    final breaking = feed.breakingArticles;

    return RefreshIndicator(
      color: ink,
      onRefresh: () => feed.refreshAll(userTopics: auth.followedTopics),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: ResponsiveHelper.pagePadding(context),
          vertical: 10.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Breaking Dispatch Banner
            if (breaking.isNotEmpty) ...[
              InkWell(
                onTap: () => onOpenArticle(breaking.first, deck: articles),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  color: AppColors.lightBreaking,
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 6.w, vertical: 2.h),
                        color: AppColors.paperWhite,
                        child: Text(
                          '⚡ FLASH',
                          style: AppTypography.deskLabel(
                            fontSize: 9.sp.clamp(8.5, 11),
                            color: AppColors.inkBlack,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          breaking.first.title,
                          style: AppTypography.uiSans(
                            fontSize: 11.5.sp.clamp(11, 13.5),
                            color: AppColors.paperWhite,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.chevron_right,
                          size: 16, color: AppColors.paperWhite),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 10.h),
            ],

            // Horizontal Category Filter Ribbon
            SizedBox(
              height: 36.h.clamp(34, 44),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: feed.categories.length,
                separatorBuilder: (_, _) => SizedBox(width: 6.w),
                itemBuilder: (context, index) {
                  final cat = feed.categories[index];
                  final selected =
                      feed.selectedCategory.toLowerCase() ==
                          cat.slug.toLowerCase();
                  return ChoiceChip(
                    selected: selected,
                    selectedColor: ink,
                    backgroundColor: AppColors.paper(isDark),
                    side: BorderSide(
                      color: selected ? ink : AppColors.rule(isDark),
                    ),
                    label: Text(
                      cat.name.toUpperCase(),
                      style: AppTypography.deskLabel(
                        fontSize: 9.5.sp.clamp(9, 11.5),
                        color: selected
                            ? (isDark
                                ? AppColors.inkBlack
                                : AppColors.paperWhite)
                            : ink,
                      ),
                    ),
                    onSelected: (_) => feed.setSelectedCategory(cat.slug),
                  );
                },
              ),
            ),
            SizedBox(height: 14.h),

            if (isTablet)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 64,
                    child: _buildMainFeedColumn(
                      context: context,
                      hero: hero,
                      rest: rest,
                      allArticles: articles,
                      feed: feed,
                      isDark: isDark,
                    ),
                  ),
                  SizedBox(width: 18.w),
                  Expanded(
                    flex: 36,
                    child: _buildTabletSidebar(
                      feed: feed,
                      isDark: isDark,
                      ink: ink,
                      subInk: subInk,
                    ),
                  ),
                ],
              )
            else
              _buildMainFeedColumn(
                context: context,
                hero: hero,
                rest: rest,
                allArticles: articles,
                feed: feed,
                isDark: isDark,
              ),

            if (!isTablet) ...[
              SizedBox(height: 12.h),
              _buildTabletSidebar(
                feed: feed,
                isDark: isDark,
                ink: ink,
                subInk: subInk,
              ),
            ],
            SizedBox(height: 76.h),
          ],
        ),
      ),
    );
  }

  Widget _buildMainFeedColumn({
    required BuildContext context,
    required Article? hero,
    required List<Article> rest,
    required List<Article> allArticles,
    required NewsFeedViewModel feed,
    required bool isDark,
  }) {
    if (hero == null) {
      final String message;
      if (feed.isSyncing && feed.articles.isEmpty) {
        message = 'Loading the latest dispatches…';
      } else if (feed.isOffline && feed.articles.isEmpty) {
        message =
            "We couldn't reach ReadMore, so there are no stories to show yet.";
      } else {
        message =
            'No dispatches currently filed under ${feed.selectedCategory}.';
      }
      return Container(
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: AppColors.paper(isDark),
          border: Border.all(color: AppColors.rule(isDark)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: AppTypography.editorialBody(
                fontSize: 15.sp.clamp(14, 17),
                color: AppColors.ink(isDark),
              ),
            ),
            if (feed.isOffline) ...[
              SizedBox(height: 12.h),
              OutlinedButton(
                onPressed: feed.isSyncing ? null : () => feed.retry(),
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeroSpotlightBroadsheetCard(
          article: hero,
          onTapRead: () => onOpenArticle(hero, deck: allArticles),
        ),
        SizedBox(height: 12.h),
        HybridAdSlot(
          placement: AdPlacement.leaderboardBanner,
          category: feed.selectedCategory,
          preferAdMob: true,
        ),
        SizedBox(height: 12.h),
        FullCoverageBroadsheetBlock(
          onOpenArticle: (a) => onOpenArticle(a, deck: allArticles),
          onOpenFullDossier: onOpenFullCoverage,
        ),
        SizedBox(height: 12.h),
        ...rest.asMap().entries.map((entry) {
          final idx = entry.key;
          final article = entry.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BroadsheetArticleCard(
                article: article,
                onTap: () => onOpenArticle(article, deck: allArticles),
              ),
              if (idx == 1) ...[
                SizedBox(height: 10.h),
                HybridAdSlot(
                  placement: AdPlacement.inFeedNative,
                  category: article.category,
                ),
              ],
              SizedBox(height: 10.h),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildTabletSidebar({
    required NewsFeedViewModel feed,
    required bool isDark,
    required Color ink,
    required Color subInk,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeatherBureauCard(
          report: feed.weatherReport,
          isLoading: feed.isWeatherLoading,
          city: feed.selectedCity,
          isDark: isDark,
          onTapChangeCity: onOpenCityTab,
        ),
        SizedBox(height: 12.h),
        // Trending tags come from real stories and may be empty: hide then.
        if (feed.trendingTags.isNotEmpty) ...[
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: AppColors.paper(isDark),
            border: Border.all(color: AppColors.rule(isDark)),
            borderRadius: BorderRadius.circular(2.r),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TRENDING FOLIO TAGS',
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: AppColors.textMuted,
                ),
              ),
              SizedBox(height: 8.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: feed.trendingTags.take(10).map((tag) {
                  return ActionChip(
                    backgroundColor: AppColors.paperSecondary(isDark),
                    side: BorderSide(color: AppColors.rule(isDark)),
                    label: Text(
                      tag,
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: ink,
                      ),
                    ),
                    onPressed: () => onSearchTag(tag),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),
        ],
        ...feed.allMarkets.take(3).map((m) => Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: MarketQuoteCard(item: m, isDark: isDark),
            )),
        MarketDataStatus(
          hasQuotes: feed.allMarkets.isNotEmpty,
          isLoading: feed.isMarketsLoading,
          attribution: feed.allMarkets.isEmpty
              ? null
              : feed.marketsAttribution(feed.allMarketsReport),
          isDark: isDark,
        ),
        SizedBox(height: 8.h),
        HybridAdSlot(
          placement: AdPlacement.sidebarRectangle,
          category: feed.selectedCategory,
        ),
      ],
    );
  }
}

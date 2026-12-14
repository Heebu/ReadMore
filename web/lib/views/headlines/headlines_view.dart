import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/ads/google_ad_banner.dart';
import '../../core/widgets/ads/sidebar_ad_rectangle.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/filter_chip_pill.dart';
import '../../core/widgets/section_header.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'widgets/articles_grid.dart';
import 'widgets/full_coverage_block.dart';
import 'widgets/hero_spotlight_card.dart';
import 'widgets/sidebar_widgets.dart';

/// Headlines view displaying the primary editorial feed, 12-category filter,
/// lead story spotlight, Google News perspective cluster, and MSN sidebar widgets.
class HeadlinesView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const HeadlinesView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final articles = vm.filteredArticles;
    final hasArticles = articles.isNotEmpty;
    final heroArticle = hasArticles ? articles.first : null;
    final remainingArticles = articles.length > 1 ? articles.sublist(1) : <Article>[];

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 12-Category Pill Filter Navbar
        _buildCategoryPillNavbar(),
        const FDSizedBox(height: 20),

        if (!isMobile && !isTablet)
          FDRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Main Editorial Column (68%)
              Expanded(
                flex: 68,
                child: FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      title: 'Top stories',
                      isDarkMode: vm.isDarkMode,
                      trailing: const FDText(
                        '● Live Updates Every 5m',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const FDSizedBox(height: 12),
                    GoogleAdBanner(vm: vm, isMobile: isMobile, category: vm.selectedCategory),
                    const FDSizedBox(height: 12),
                    if (heroArticle != null) ...[
                      HeroSpotlightCard(article: heroArticle, vm: vm),
                      const FDSizedBox(height: 24),
                      if (vm.selectedCategory == 'top') ...[
                        FullCoverageBlock(vm: vm),
                        const FDSizedBox(height: 28),
                      ],
                      if (remainingArticles.isNotEmpty)
                        ArticlesGrid(articles: remainingArticles, columns: 2, vm: vm),
                    ] else
                      _buildEmptyState(),
                  ],
                ),
              ),
              const FDSizedBox(width: 32),

              // MSN-Style Sidebar Column (32%)
              Expanded(
                flex: 32,
                child: FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WeatherSidebarWidget(vm: vm),
                    const FDSizedBox(height: 20),
                    MarketWatchSidebarWidget(vm: vm),
                    const FDSizedBox(height: 20),
                    SidebarAdRectangle(vm: vm, category: vm.selectedCategory),
                    const FDSizedBox(height: 20),
                    if (vm.trendingTags.isNotEmpty) ...[
                      TrendingTopicsSidebarWidget(vm: vm),
                      const FDSizedBox(height: 20),
                    ],
                    TopReadLeaderboardWidget(vm: vm),
                    const FDSizedBox(height: 20),
                    MorningBriefingPromoWidget(vm: vm),
                    const FDSizedBox(height: 20),
                    const NewsletterWidget(),
                  ],
                ),
              ),
            ],
          )
        else
          FDColumn(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: 'Top stories',
                isDarkMode: vm.isDarkMode,
              ),
              const FDSizedBox(height: 12),
              GoogleAdBanner(vm: vm, isMobile: isMobile, category: vm.selectedCategory),
              const FDSizedBox(height: 12),
              if (heroArticle != null) ...[
                HeroSpotlightCard(article: heroArticle, vm: vm),
                const FDSizedBox(height: 20),
                if (vm.selectedCategory == 'top') ...[
                  FullCoverageBlock(vm: vm),
                  const FDSizedBox(height: 20),
                ],
                if (remainingArticles.isNotEmpty)
                  ArticlesGrid(articles: remainingArticles, columns: isTablet ? 2 : 1, vm: vm),
              ] else
                _buildEmptyState(),
              const FDSizedBox(height: 32),
              WeatherSidebarWidget(vm: vm),
              const FDSizedBox(height: 20),
              MarketWatchSidebarWidget(vm: vm),
              if (vm.trendingTags.isNotEmpty) ...[
                const FDSizedBox(height: 20),
                TrendingTopicsSidebarWidget(vm: vm),
              ],
            ],
          ),
      ],
    );
  }

  /// Honest empty state: loading, offline (with Retry), or genuinely empty.
  Widget _buildEmptyState() {
    if (vm.isInitialLoading) {
      return const EmptyStateWidget(
        emoji: '⏳',
        title: 'Loading the latest stories…',
        description: 'Fetching stories from the ReadMore newsroom.',
      );
    }
    if (vm.isOffline) {
      return EmptyStateWidget(
        emoji: '📡',
        title: "Can't reach ReadMore right now",
        description: 'Check your connection and try again. We never show made-up stories in their place.',
        actionLabel: vm.isRetrying ? 'Retrying…' : 'Retry',
        onAction: () => vm.retrySync(),
      );
    }
    return EmptyStateWidget(
      emoji: '📰',
      title: 'No stories in this section yet',
      description: 'Try another category or go back to top stories.',
      actionLabel: 'Back to Top Stories',
      onAction: () => vm.setSelectedCategory('top'),
    );
  }

  Widget _buildCategoryPillNavbar() {
    return FDSingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: FDRow(
        children: vm.categories.map((cat) {
          final isSelected = vm.selectedCategory.toLowerCase() == cat.slug.toLowerCase();

          return FilterChipPill(
            label: cat.name,
            iconOrEmoji: _getCategoryEmoji(cat.slug),
            isSelected: isSelected,
            onTap: () => vm.setSelectedCategory(cat.slug),
            isDarkMode: vm.isDarkMode,
          );
        }).toList(),
      ),
    );
  }

  /// Material icon per category, shown in the filter pill.
  String _getCategoryEmoji(String slug) {
    switch (slug.toLowerCase()) {
      case 'for_you':
      case 'for-you':
        return 'auto_awesome';
      case 'local':
        return 'location_on';
      case 'world':
      case 'international':
        return 'public';
      case 'tech':
        return 'memory';
      case 'business':
        return 'trending_up';
      case 'sports':
        return 'sports_soccer';
      case 'entertainment':
        return 'movie';
      case 'science':
        return 'science';
      case 'health':
        return 'favorite';
      case 'lifestyle':
        return 'spa';
      case 'gists':
        return 'forum';
      case 'food':
        return 'restaurant';
      case 'opinion':
        return 'edit_note';
      default:
        return 'bolt';
    }
  }
}

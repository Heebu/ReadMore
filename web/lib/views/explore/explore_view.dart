import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../for_you/page_kit.dart';
import '../headlines/widgets/articles_grid.dart';

/// Explore: free-text search, trending topics and sort controls.
class ExploreView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const ExploreView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final results = vm.exploreArticles;

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(
          palette: p,
          isMobile: isMobile,
          eyebrow: 'Search',
          title: 'Explore',
          subtitle: 'Find stories by topic, event, person or author.',
        ),
        const FDSizedBox(height: 22),

        // Search bar
        Reveal(
          index: 1,
          child: FDContainer(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              boxShadow: p.cardShadow,
            ),
            child: AppTextField(
              key: const ValueKey('explore-search-input'),
              value: vm.searchQuery,
              placeholder: 'Search topics, events, people or authors…',
              ariaLabel: 'Search topics, events, people or authors',
              backgroundColor: p.surface,
              borderColor: p.border,
              focusColor: p.accent,
              focusRingColor: p.accentSoft,
              placeholderColor: p.textSubtle,
              borderRadius: AppRadius.pill,
              padding: const EdgeInsets.only(left: 50, right: 48, top: 16, bottom: 16),
              style: TextStyle(fontSize: 16, fontFamily: AppFonts.body, color: p.text),
              prefixIcon: FDContainer(
                padding: const EdgeInsets.only(left: 10),
                child: FDIcon(icon: FDIcons.search, size: 22, color: p.accent),
              ),
              suffixIcon: vm.searchQuery.trim().isNotEmpty
                  ? FDInkWell(
                      onTap: () => vm.clearSearchQuery(),
                      hoverColor: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: FDContainer(
                        padding: const EdgeInsets.all(6),
                        child: FDIcon(icon: FDIcons.close, size: 18, color: p.textMuted),
                      ),
                    )
                  : null,
              onChanged: (val) => vm.setSearchQuery(val),
              onSubmitted: (val) => vm.setSearchQuery(val),
            ),
          ),
        ),
        const FDSizedBox(height: 18),

        // Trending topics (real topics only; hidden when there are none)
        if (vm.trendingTags.isNotEmpty)
          Reveal(
            index: 2,
            child: FDRow(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 10,
              children: [
                FDRow(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: 5,
                  cssStyle: const {'flex-shrink': '0'},
                  children: [
                    FDIcon(icon: 'trending_up', size: 18, color: p.accent),
                    if (!isMobile) Eyebrow('Trending', palette: p),
                  ],
                ),
                Expanded(
                  child: ChipScroller(
                    children: [
                      for (final t in vm.trendingTags)
                        SelectChip(
                          label: t,
                          dense: true,
                          selected: vm.searchQuery.trim().toLowerCase() == t.replaceAll('#', '').toLowerCase(),
                          palette: p,
                          onTap: () => vm.setSearchQuery(t.replaceAll('#', '')),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const FDSizedBox(height: 22),

        // Result count + sort
        Reveal(
          index: 3,
          child: FDWrap(
            alignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            cssStyle: const {'width': '100%', 'max-width': '100%'},
            children: [
              FDText.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${results.length}',
                      style: TextStyle(color: p.accent, fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: ' ${results.length == 1 ? 'story' : 'stories'}'),
                  ],
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  fontFamily: AppFonts.display,
                  letterSpacing: -0.3,
                  color: p.text,
                ),
              ),
              FDContainer(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: FDRow(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    SelectChip(
                      label: 'Latest',
                      icon: 'schedule',
                      dense: true,
                      selected: vm.sortBy == 'latest',
                      palette: p,
                      onTap: () => vm.setSortBy('latest'),
                    ),
                    SelectChip(
                      label: 'Most read',
                      icon: 'local_fire_department',
                      dense: true,
                      selected: vm.sortBy == 'most_read',
                      palette: p,
                      onTap: () => vm.setSortBy('most_read'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const FDSizedBox(height: 18),

        // Results or empty state
        if (results.isEmpty)
          const Reveal(
            index: 4,
            child: EmptyStateWidget(
              emoji: '🔍',
              title: 'No stories match your search',
              description: 'Try a broader keyword, or pick one of the trending topics above.',
            ),
          )
        else
          Reveal(
            index: 4,
            child: ArticlesGrid(articles: results, columns: isMobile ? 1 : (isTablet ? 2 : 3), vm: vm),
          ),
      ],
    );
  }
}

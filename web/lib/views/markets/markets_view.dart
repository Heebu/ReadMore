import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/live_data_status.dart';
import '../../core/widgets/market_quote_card.dart';
import '../../core/widgets/section_header.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../for_you/page_kit.dart';
import '../headlines/widgets/articles_grid.dart';

/// Markets: sector switcher, delayed quote cards with watchlist toggles and
/// business news.
class MarketsView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const MarketsView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final sectorTabs = ['All', 'Indices', 'Crypto', 'Tech Equities', 'Commodities', 'Currencies'];
    final items = vm.marketTickers;

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(
          palette: p,
          isMobile: isMobile,
          leading: LiveDot(palette: p),
          eyebrow: 'Delayed quotes',
          title: 'Markets',
          subtitle: 'Indices, crypto, equities, commodities and currencies, plus the business stories moving them.',
        ),
        const FDSizedBox(height: 20),

        // Sector switcher
        ChipScroller(
          children: [
            for (final sector in sectorTabs)
              SelectChip(
                label: sector,
                selected: vm.selectedMarketSector == sector,
                palette: p,
                onTap: () => vm.setSelectedMarketSector(sector),
              ),
          ],
        ),
        const FDSizedBox(height: 20),

        // Quote cards (real, delayed quotes only)
        if (items.isEmpty)
          Reveal(
            index: 1,
            child: SectionCard(
              palette: p,
              padding: const EdgeInsets.all(20),
              child: FDRow(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 14,
                children: [
                  IconBadge(icon: 'show_chart', palette: p),
                  Expanded(
                    child: LiveDataNote(
                      text: vm.marketsState == WidgetLoadState.loading
                          ? 'Loading market data…'
                          : (vm.marketsState == WidgetLoadState.unavailable
                              ? 'Market data unavailable right now.'
                              : 'No quotes available for this sector right now.'),
                      isDarkMode: vm.isDarkMode,
                      italic: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        FDWrap(
          spacing: 16,
          runSpacing: 16,
          cssStyle: const {'width': '100%', 'max-width': '100%'},
          children: [
            for (var i = 0; i < items.length; i++)
              Reveal(
                index: i,
                child: MarketQuoteCard(
                  item: items[i],
                  vm: vm,
                  width: isMobile ? null : (isTablet ? 280 : 320),
                ),
              ),
          ],
        ),
        if (items.isNotEmpty && vm.marketsAttribution != null) ...[
          const FDSizedBox(height: 12),
          LiveDataNote(text: vm.marketsAttribution!, isDarkMode: vm.isDarkMode),
        ],
        const FDSizedBox(height: 36),

        // Business news
        Reveal(
          index: 2,
          child: SectionHeader(
            title: 'Business news',
            accentColor: p.accent,
            isDarkMode: vm.isDarkMode,
          ),
        ),
        const FDSizedBox(height: 16),
        Reveal(
          index: 3,
          child: ArticlesGrid(
            articles: vm.marketArticles,
            columns: isMobile ? 1 : 2,
            vm: vm,
          ),
        ),
      ],
    );
  }
}

import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import 'interaction_pill.dart';

/// Market quote card (Markets hub, sidebars): symbol, name, price, change
/// badge (green up / red down) and a watchlist star that pops when added.
class MarketQuoteCard extends StatelessWidget {
  final MarketTickerItem item;
  final NewsAppViewModel vm;
  final double? width;

  const MarketQuoteCard({
    required this.item,
    required this.vm,
    this.width,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final isWatched = vm.isWatched(item.symbol);
    final trend = item.isPositive ? p.positive : p.negative;
    final trendSoft = item.isPositive
        ? (p.isDark ? const FlartColor('rgba(61, 214, 140, 0.14)') : const FlartColor('rgba(26, 158, 85, 0.10)'))
        : p.accentSoft;

    return FDContainer(
      width: width,
      cssStyle: width == null ? const {'width': '100%', 'max-width': '100%', 'box-sizing': 'border-box'} : null,
      child: HoverLift(
        palette: p,
        radius: AppRadius.lg,
        lift: 3,
        padding: const EdgeInsets.all(18),
        child: FDColumn(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FDRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FDColumn(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FDText(
                        item.symbol,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          fontFamily: AppFonts.display,
                          letterSpacing: -0.2,
                          color: p.text,
                        ),
                      ),
                      const FDSizedBox(height: 2),
                      FDText(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                InkGuard(
                  onTap: () => vm.toggleWatchlist(item.symbol),
                  label: isWatched ? 'Remove from watchlist' : 'Add to watchlist',
                  child: FDAnimatedContainer(
                    duration: AppMotion.medium,
                    curve: Curves.fastOutSlowIn,
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isWatched ? p.accentSoft : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: AnimatedRotation(
                      turns: isWatched ? 0.2 : 0,
                      duration: AppMotion.slow,
                      curve: Curves.fastOutSlowIn,
                      child: AnimatedScale(
                        scale: isWatched ? 1.15 : 1.0,
                        duration: AppMotion.medium,
                        curve: Curves.bounceOut,
                        child: FDIcon(
                          icon: isWatched ? 'star' : 'star_border',
                          size: 18,
                          color: isWatched ? p.accent : p.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const FDSizedBox(height: 16),
            FDRow(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FDText(
                  '\$${item.price.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppFonts.display,
                    letterSpacing: -0.6,
                    color: p.text,
                  ),
                ),
                FDContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: trendSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: FDRow(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: 3,
                    children: [
                      FDIcon(icon: item.isPositive ? 'trending_up' : 'trending_down', size: 14, color: trend),
                      FDText(
                        '${item.isPositive ? '+' : ''}${item.changePercent}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFamily: AppFonts.display,
                          color: trend,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

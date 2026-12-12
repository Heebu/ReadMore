import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../widgets/broadsheet_article_card.dart';
import '../widgets/market_ticker_ribbon.dart';
import 'front_page_screen.dart';

/// Finance & Trade screen showcasing live Bourse sparklines and market reporting.
class MarketsScreen extends StatelessWidget {
  final OpenArticleCallback onOpenArticle;

  const MarketsScreen({required this.onOpenArticle, super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final ink = AppColors.ink(isDark);
    final businessArticles = feed.articles
        .where((a) => a.category.toLowerCase() == 'business')
        .toList();
    final deck =
        businessArticles.isNotEmpty ? businessArticles : feed.articles;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        Text(
          'FINANCIAL BOURSE & COMMODITY DESK',
          style: AppTypography.deskLabel(
            fontSize: 10.5.sp.clamp(10, 12.5),
            color: AppColors.textMuted,
          ),
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: NewsFeedViewModel.marketSectors.map((sector) {
            final selected = feed.selectedMarketSector == sector;
            return ChoiceChip(
              selected: selected,
              selectedColor: ink,
              backgroundColor: AppColors.paper(isDark),
              label: Text(
                sector.toUpperCase(),
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: selected
                      ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                      : ink,
                ),
              ),
              onSelected: (_) => feed.setMarketSector(sector),
            );
          }).toList(),
        ),
        SizedBox(height: 12.h),
        ...feed.markets.map((item) => Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: MarketQuoteCard(item: item, isDark: isDark),
            )),
        MarketDataStatus(
          hasQuotes: feed.markets.isNotEmpty,
          isLoading: feed.isMarketsLoading,
          attribution: feed.marketsAttribution(),
          isDark: isDark,
        ),
        SizedBox(height: 14.h),
        Text(
          'BUSINESS & ECONOMIC DISPATCHES',
          style: AppTypography.deskLabel(
            fontSize: 10.5.sp.clamp(10, 12.5),
            color: AppColors.textMuted,
          ),
        ),
        SizedBox(height: 8.h),
        ...deck.map((article) => Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: BroadsheetArticleCard(
                article: article,
                onTap: () => onOpenArticle(article, deck: deck),
              ),
            )),
      ],
    );
  }
}

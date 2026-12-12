import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/news_feed_viewmodel.dart';
import '../widgets/broadsheet_article_card.dart';
import '../widgets/weather_card.dart';
import 'front_page_screen.dart';

/// Local Bureau & Weather Station screen syncing selected city with masthead edition.
class CityChronicleScreen extends StatelessWidget {
  final OpenArticleCallback onOpenArticle;

  const CityChronicleScreen({
    required this.onOpenArticle,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final feed = context.watch<NewsFeedViewModel>();
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final localItems = feed.localArticles;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        ResponsiveHelper.pagePadding(context),
        12.h,
        ResponsiveHelper.pagePadding(context),
        84.h,
      ),
      children: [
        Text(
          'CITY CHRONICLE • REGIONAL BUREAUS',
          style: AppTypography.deskLabel(
            fontSize: 10.5.sp.clamp(10, 12.5),
            color: subInk,
          ),
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: NewsFeedViewModel.availableCities.map((city) {
            final selected = feed.selectedCity == city;
            return ChoiceChip(
              selected: selected,
              selectedColor: ink,
              backgroundColor: AppColors.paper(isDark),
              side: BorderSide(color: selected ? ink : AppColors.rule(isDark)),
              label: Text(
                city.toUpperCase(),
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: selected
                      ? (isDark ? AppColors.inkBlack : AppColors.paperWhite)
                      : ink,
                ),
              ),
              onSelected: (_) => feed.setCity(city),
            );
          }).toList(),
        ),
        SizedBox(height: 12.h),
        WeatherBureauCard(
          report: feed.weatherReport,
          isLoading: feed.isWeatherLoading,
          city: feed.selectedCity,
          isDark: isDark,
        ),
        SizedBox(height: 12.h),
        if (localItems.isEmpty)
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: AppColors.paper(isDark),
              border: Border.all(color: AppColors.rule(isDark)),
            ),
            child: Text(
              'No dedicated bureau dispatches received for ${feed.selectedCity} yet. Pull Front Page to refresh feeds.',
              style: AppTypography.editorialBody(
                fontSize: 14.5.sp.clamp(13.5, 16.5),
                color: subInk,
              ),
            ),
          )
        else
          ...localItems.map((article) => Padding(
                padding: EdgeInsets.only(bottom: 10.h),
                child: BroadsheetArticleCard(
                  article: article,
                  onTap: () => onOpenArticle(article, deck: localItems),
                ),
              )),
      ],
    );
  }
}

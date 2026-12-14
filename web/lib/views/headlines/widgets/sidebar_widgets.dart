import 'package:flartdart/flartdart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/filter_chip_pill.dart';
import '../../../core/widgets/live_data_status.dart';
import '../../../core/widgets/ranked_article_tile.dart';
import '../../../viewmodels/news_app_viewmodel.dart';

/// Sidebar Widget: Local Weather Snapshot with 3-day outlook in broadsheet styling.
/// Shows real weather only: a loading note, then the live reading with its
/// attribution, or an "unavailable" note. Never a made-up default.
class WeatherSidebarWidget extends StatelessWidget {
  final NewsAppViewModel vm;

  const WeatherSidebarWidget({required this.vm, super.key});

  @override
  Widget build(BuildContext context) {
    final weather = vm.currentWeather;
    final state = vm.weatherState;

    return FDContainer(
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).border,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FDWrap(
            alignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            cssStyle: const {'width': '100%', 'max-width': '100%'},
            children: [
              FDText(
                'Weather',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  fontFamily: AppFonts.display,
                  letterSpacing: 0.08,
                  color: AppPalette.of(vm.isDarkMode).textSecondary,
                ),
              ),
              FDGestureDetector(
                onTap: () => vm.setActiveScreen('local'),
                child: FDText(
                  '📍 ${vm.selectedCity.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 10,
                    fontFamily: AppFonts.display,
                    color: AppPalette.of(vm.isDarkMode).inverse,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const FDSizedBox(height: 14),
          if (weather == null)
            LiveDataNote(
              text: state == WidgetLoadState.loading
                  ? 'Loading weather for ${vm.selectedCity}…'
                  : 'Weather unavailable for ${vm.selectedCity} right now.',
              isDarkMode: vm.isDarkMode,
              italic: true,
            )
          else ...[
          FDRow(
            children: [
              const FDText('🌤️', style: TextStyle(fontSize: 32)),
              const FDSizedBox(width: 14),
              FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FDText(
                    '${weather.temperatureC.toInt()}°C',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      fontFamily: AppFonts.display,
                      color: AppPalette.of(vm.isDarkMode).text,
                    ),
                  ),
                  FDText(
                    weather.condition,
                    style: TextStyle(
                      fontSize: 12,
                      fontFamily: AppFonts.body,
                      fontStyle: FontStyle.italic,
                      color: AppPalette.of(vm.isDarkMode).textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (weather.stationCode.isNotEmpty || weather.airQualityIndex > 0) ...[
            const FDSizedBox(height: 6),
            LiveDataNote(
              text: [
                if (weather.stationCode.isNotEmpty) 'Station ${weather.stationCode}',
                if (weather.airQualityIndex > 0) 'AQI ${weather.airQualityIndex}',
              ].join(' · '),
              isDarkMode: vm.isDarkMode,
            ),
          ],
          if (weather.forecast.isNotEmpty) ...[
            const FDSizedBox(height: 12),
            FDDivider(color: AppPalette.of(vm.isDarkMode).border),
            const FDSizedBox(height: 10),
            FDRow(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: weather.forecast.map((f) {
                return _buildForecastDay(
                  f.day,
                  f.iconCode,
                  '${f.temperatureC.toInt()}°C',
                  vm.isDarkMode,
                );
              }).toList(),
            ),
          ],
          if (vm.weatherAttribution != null) ...[
            const FDSizedBox(height: 10),
            LiveDataNote(text: vm.weatherAttribution!, isDarkMode: vm.isDarkMode),
          ],
          ],
        ],
      ),
    );
  }

  static Widget _buildForecastDay(String day, String icon, String temp, bool isDark) {
    return FDColumn(
      children: [
        FDText(
          day.toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            fontFamily: AppFonts.display,
            color: isDark ? const FlartColor('#8E8C85') : const FlartColor('#666666'),
          ),
        ),
        const FDSizedBox(height: 3),
        FDText(icon, style: const TextStyle(fontSize: 14)),
        const FDSizedBox(height: 3),
        FDText(
          temp,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            fontFamily: AppFonts.display,
            color: isDark ? FlartColors.white : FlartColors.black,
          ),
        ),
      ],
    );
  }
}

/// Sidebar Widget: Real-time financial market quotes in broadsheet format.
class MarketWatchSidebarWidget extends StatelessWidget {
  final NewsAppViewModel vm;

  const MarketWatchSidebarWidget({required this.vm, super.key});

  @override
  Widget build(BuildContext context) {
    final tickers = vm.allMarketTickers;
    final state = vm.marketsStateFor('All');
    final attribution = vm.marketsAttributionFor('All');
    return FDContainer(
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).border,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FDWrap(
            alignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            cssStyle: const {'width': '100%', 'max-width': '100%'},
            children: [
              FDText(
                'Markets',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  fontFamily: AppFonts.display,
                  letterSpacing: 0.08,
                  color: AppPalette.of(vm.isDarkMode).textSecondary,
                ),
              ),
              FDContainer(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: FDText(
                  vm.isShowingSampleData ? 'SAMPLE' : 'Delayed quotes',
                  style: TextStyle(
                    fontSize: 9,
                    fontFamily: AppFonts.display,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.06,
                    color: AppPalette.of(vm.isDarkMode).inverse,
                  ),
                ),
              ),
            ],
          ),
          const FDSizedBox(height: 12),
          if (tickers.isEmpty)
            LiveDataNote(
              text: state == WidgetLoadState.loading
                  ? 'Loading market data…'
                  : 'Market data unavailable right now.',
              isDarkMode: vm.isDarkMode,
              italic: true,
            ),
          FDColumn(
            children: tickers.take(4).map((m) {
              return FDContainer(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppPalette.of(vm.isDarkMode).bg,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: AppPalette.of(vm.isDarkMode).border,
                    width: 1,
                  ),
                ),
                child: FDRow(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    FDColumn(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FDText(
                          m.symbol,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            fontFamily: AppFonts.display,
                            color: AppPalette.of(vm.isDarkMode).inverse,
                          ),
                        ),
                        FDText(
                          m.name,
                          style: TextStyle(
                            fontSize: 10,
                            fontFamily: AppFonts.body,
                            color: AppPalette.of(vm.isDarkMode).textMuted,
                          ),
                        ),
                      ],
                    ),
                    FDRow(
                      children: [
                        FDText(
                          '\$${m.price.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFamily: AppFonts.display,
                            color: AppPalette.of(vm.isDarkMode).text,
                          ),
                        ),
                        const FDSizedBox(width: 8),
                        FDContainer(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppPalette.of(vm.isDarkMode).border,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: FDText(
                            '${m.isPositive ? '▲ +' : '▼ -'}${m.changePercent.abs()}%',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              fontFamily: AppFonts.display,
                              color: AppPalette.of(vm.isDarkMode).inverse,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          if (tickers.isNotEmpty && attribution != null) ...[
            const FDSizedBox(height: 4),
            LiveDataNote(text: attribution, isDarkMode: vm.isDarkMode),
          ],
        ],
      ),
    );
  }
}

/// Sidebar Widget: Trending topic hashtag pills.
class TrendingTopicsSidebarWidget extends StatelessWidget {
  final NewsAppViewModel vm;

  const TrendingTopicsSidebarWidget({required this.vm, super.key});

  @override
  Widget build(BuildContext context) {
    // Topics come from real stories; hide the section when there are none.
    if (vm.trendingTags.isEmpty) return const FDSizedBox(height: 0);
    return FDContainer(
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).border,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FDText(
            'Topics',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFamily: AppFonts.display,
              letterSpacing: 0.08,
              color: AppPalette.of(vm.isDarkMode).textSecondary,
            ),
          ),
          const FDSizedBox(height: 12),
          FDWrap(
            spacing: 6,
            runSpacing: 6,
            children: vm.trendingTags.map((tag) {
              return FilterChipPill(
                label: tag,
                isSelected: false,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                onTap: () {
                  vm.setActiveScreen('explore');
                  vm.setSearchQuery(tag.replaceAll('#', ''));
                },
                isDarkMode: vm.isDarkMode,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Sidebar Widget: Ranked leaderboard of editor's top reads.
class TopReadLeaderboardWidget extends StatelessWidget {
  final NewsAppViewModel vm;

  const TopReadLeaderboardWidget({required this.vm, super.key});

  @override
  Widget build(BuildContext context) {
    final topStories = (vm.trendingArticles.isNotEmpty ? vm.trendingArticles : vm.headlinesArticles)
        .take(4)
        .toList();

    return FDContainer(
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).border,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FDText(
            'Most read',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFamily: AppFonts.display,
              letterSpacing: 0.08,
              color: AppPalette.of(vm.isDarkMode).textSecondary,
            ),
          ),
          const FDSizedBox(height: 12),
          FDColumn(
            children: topStories.asMap().entries.map((entry) {
              return RankedArticleTile(
                rank: entry.key + 1,
                article: entry.value,
                vm: vm,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Sidebar Widget: Morning Audio Briefing promo CTA in letterpress styling.
class MorningBriefingPromoWidget extends StatelessWidget {
  final NewsAppViewModel vm;

  const MorningBriefingPromoWidget({required this.vm, super.key});

  @override
  Widget build(BuildContext context) {
    return FDContainer(
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).borderStrong,
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FDRow(
            children: const [
              FDText(
                '✦',
                style: TextStyle(fontSize: 14, color: FlartColors.white),
              ),
              FDSizedBox(width: 8),
              FDText(
                'Morning briefing',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  fontFamily: AppFonts.display,
                  letterSpacing: 0.1,
                  color: FlartColors.white,
                ),
              ),
            ],
          ),
          const FDSizedBox(height: 8),
          const FDText(
            'Five-minute spoken intelligence digest of today’s principal geopolitical and economic developments.',
            style: TextStyle(
              fontSize: 12,
              fontFamily: AppFonts.body,
              height: 1.45,
              color: FlartColor('#D4CFBE'),
            ),
          ),
          const FDSizedBox(height: 14),
          FDGestureDetector(
            onTap: () => vm.toggleBottomBriefing(),
            child: FDContainer(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: FlartColors.white,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: FDRow(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FDIcon(
                    icon: vm.isBriefingPlaying ? FDIcons.pause : FDIcons.play_arrow,
                    size: 14,
                    color: FlartColors.black,
                  ),
                  const FDSizedBox(width: 6),
                  FDText(
                    vm.isBriefingPlaying ? 'Pause briefing' : 'Listen · 5 min',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      fontFamily: AppFonts.display,
                      letterSpacing: 0.08,
                      color: FlartColors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sidebar Widget: Executive Daily Newsletter subscribe form in editorial broadsheet styling.
class NewsletterWidget extends StatefulWidget {
  const NewsletterWidget({super.key});

  @override
  State<NewsletterWidget> createState() => _NewsletterWidgetState();
}

class _NewsletterWidgetState extends State<NewsletterWidget> {
  String _email = '';
  String? _status;
  bool _isError = false;

  void _submit() {
    final trimmed = _email.trim();
    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
      setState(() {
        _isError = true;
        _status = 'Please enter a valid email address.';
      });
      return;
    }
    setState(() {
      _isError = false;
      _status = '✓ Subscribed $trimmed to the Daily Gazette.';
      _email = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return FDContainer(
      decoration: BoxDecoration(
        color: const FlartColor('#111111'),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: const FlartColor('#333333'), width: 1),
      ),
      padding: const EdgeInsets.all(18),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FDText(
            'About ReadMore',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              fontFamily: AppFonts.display,
              letterSpacing: 0.1,
              color: FlartColors.white,
            ),
          ),
          const FDSizedBox(height: 6),
          const FDText(
            'A morning email with the stories that matter.',
            style: TextStyle(
              fontSize: 12,
              fontFamily: AppFonts.body,
              height: 1.45,
              color: FlartColor('#C8C6BD'),
            ),
          ),
          const FDSizedBox(height: 14),
          FDRow(
            children: [
              Expanded(
                child: AppTextField(
                  key: const ValueKey('newsletter-email-input'),
                  value: _email,
                  placeholder: 'Your email address...',
                  keyboardType: TextInputType.email,
                  backgroundColor: const FlartColor('rgba(255, 255, 255, 0.08)'),
                  borderColor: const FlartColor('#444444'),
                  borderRadius: 2,
                  style: const TextStyle(fontSize: 13, color: FlartColors.white),
                  onChanged: (val) => _email = val,
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const FDSizedBox(width: 8),
              FDElevatedButton(
                onPressed: _submit,
                style: FDElevatedButton.styleFrom(
                  backgroundColor: FlartColors.white,
                  shape: BorderRadius.circular(AppRadius.sm),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                child: const FDText(
                  'JOIN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    fontFamily: AppFonts.display,
                    letterSpacing: 0.08,
                    color: FlartColors.black,
                  ),
                ),
              ),
            ],
          ),
          if (_status != null) ...[
            const FDSizedBox(height: 8),
            FDText(
              _status!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _isError ? const FlartColor('#EF4444') : const FlartColor('#10B981'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

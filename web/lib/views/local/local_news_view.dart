import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../core/widgets/live_data_status.dart';
import '../../core/widgets/section_header.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../for_you/page_kit.dart';
import '../headlines/widgets/articles_grid.dart';

/// Local: city switcher, live weather card and the selected city's stories.
class LocalNewsView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const LocalNewsView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final cities = ['New York', 'London', 'Tokyo', 'Lagos', 'Paris', 'San Francisco'];
    final weather = vm.currentWeather;

    final articlesToShow = vm.localArticles;

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(
          palette: p,
          isMobile: isMobile,
          eyebrow: 'Local',
          title: 'Around ${vm.selectedCity}',
          subtitle: 'Weather and the latest stories from the city you choose.',
        ),
        const FDSizedBox(height: 20),

        // City switcher
        ChipScroller(
          children: [
            for (final city in cities)
              SelectChip(
                label: city,
                icon: vm.selectedCity == city ? 'location_on' : null,
                selected: vm.selectedCity == city,
                palette: p,
                onTap: () => vm.setSelectedCity(city),
              ),
          ],
        ),
        const FDSizedBox(height: 20),

        // Weather (real data only; loading / unavailable notes otherwise)
        Reveal(
          index: 1,
          child: weather == null
              ? SectionCard(
                  palette: p,
                  padding: EdgeInsets.all(isMobile ? 18 : 24),
                  child: FDRow(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    spacing: 14,
                    children: [
                      IconBadge(icon: 'partly_cloudy_day', palette: p),
                      Expanded(
                        child: LiveDataNote(
                          text: vm.weatherState == WidgetLoadState.loading
                              ? 'Loading weather for ${vm.selectedCity}…'
                              : 'Weather unavailable for ${vm.selectedCity} right now.',
                          isDarkMode: vm.isDarkMode,
                          italic: true,
                        ),
                      ),
                    ],
                  ),
                )
              : SectionCard(
                  palette: p,
                  padding: EdgeInsets.all(isMobile ? 20 : 28),
                  child: FDWrap(
                    alignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 20,
                    runSpacing: 18,
                    cssStyle: const {'width': '100%', 'max-width': '100%'},
                    children: [
                      FDContainer(
                        cssStyle: const {'min-width': '0', 'max-width': '100%', 'flex': '1 1 300px'},
                        child: FDColumn(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            FDRow(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              spacing: 8,
                              children: [
                                LiveDot(palette: p),
                                Eyebrow('Weather now', palette: p, accent: true),
                              ],
                            ),
                            FDText(
                              '${vm.selectedCity}, ${weather.country}',
                              style: TextStyle(
                                fontSize: isMobile ? 22 : 26,
                                fontWeight: FontWeight.w700,
                                fontFamily: AppFonts.display,
                                letterSpacing: -0.5,
                                color: p.text,
                              ),
                            ),
                            FDText(
                              weather.condition,
                              style: TextStyle(fontSize: 14, fontFamily: AppFonts.body, color: p.textMuted),
                            ),
                            const FDSizedBox(height: 2),
                            FDWrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SoftPill('Humidity ${weather.humidity}%', palette: p, icon: 'water_drop'),
                                SoftPill('Wind ${weather.windSpeedKmh} km/h', palette: p, icon: 'air'),
                                if (weather.airQualityIndex > 0)
                                  SoftPill('Air quality ${weather.airQualityIndex}', palette: p, icon: 'eco'),
                                if (weather.stationCode.isNotEmpty)
                                  SoftPill('Station ${weather.stationCode}', palette: p, icon: 'sensors'),
                              ],
                            ),
                            if (vm.weatherAttribution != null)
                              LiveDataNote(text: vm.weatherAttribution!, isDarkMode: vm.isDarkMode),
                          ],
                        ),
                      ),
                      Reveal(
                        index: 2,
                        scale: 0.9,
                        offsetY: 0,
                        child: FDText.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '${weather.temperatureC.toInt()}'),
                              TextSpan(text: '°C', style: TextStyle(color: p.accent, fontSize: isMobile ? 26 : 32)),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: isMobile ? 56 : 72,
                            fontWeight: FontWeight.w700,
                            fontFamily: AppFonts.display,
                            letterSpacing: -2,
                            height: 1,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const FDSizedBox(height: 32),

        // City stories or empty state
        Reveal(
          index: 2,
          child: SectionHeader(
            title: 'Top stories in ${vm.selectedCity}',
            accentColor: p.accent,
            isDarkMode: vm.isDarkMode,
          ),
        ),
        const FDSizedBox(height: 16),
        if (articlesToShow.isEmpty)
          Reveal(
            index: 3,
            child: EmptyStateWidget(
              emoji: '🗞️',
              title: 'No local stories for ${vm.selectedCity} yet',
              description: 'There is nothing new from ${vm.selectedCity} right now. Try another city or browse top stories.',
              actionLabel: 'Browse top stories',
              onAction: () => vm.setActiveScreen('headlines'),
            ),
          )
        else
          Reveal(
            index: 3,
            child: ArticlesGrid(
              articles: articlesToShow,
              columns: isMobile ? 1 : 2,
              vm: vm,
            ),
          ),
      ],
    );
  }
}

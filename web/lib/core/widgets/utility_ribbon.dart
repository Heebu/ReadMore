import 'package:flartdart/flartdart.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../utils/time_formatter.dart';
import '../utils/web_dom_helper.dart';
import 'centered_shell.dart';

/// Top MSN-style utility ribbon for live weather, market quotes, and edition.
class UtilityRibbon extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const UtilityRibbon({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final weather = vm.currentWeather;
    // Fewer quotes on narrower desktops so the strip never overlaps the date.
    final ribbonTickers = vm.allMarketTickers.take(viewportSize().$1 < 1280 ? 2 : 4).toList();
    final small = TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted);

    return FDContainer(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.border, width: 1)),
      ),
      child: CenteredShell(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 28, vertical: 7),
        child: FDRow(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Date and local weather
            FDInkWell(
              onTap: () => vm.setActiveScreen('local'),
              hoverColor: FlartColors.transparent,
              child: FDRow(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 10,
                cssStyle: const {'white-space': 'nowrap'},
                children: [
                  FDText(isMobile ? formatShortDate(DateTime.now()) : formatLongDate(DateTime.now()), style: small.copyWith(fontWeight: FontWeight.w600, color: p.textSecondary)),
                  if (weather != null) ...[
                    FDContainer(width: 1, height: 12, color: p.borderStrong),
                    FDIcon(icon: 'thermostat', size: 15, color: p.accent),
                    FDText(isMobile ? '${weather.temperatureC.round()}°C' : '${vm.selectedCity} ${weather.temperatureC.round()}°C', style: small),
                  ],
                ],
              ),
            ),

            FDRow(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 16,
              children: [
                // Real (delayed) quotes only; hidden when market data is unavailable.
                if (!isMobile && !isTablet && ribbonTickers.isNotEmpty)
                  FDInkWell(
                    onTap: () => vm.setActiveScreen('markets'),
                    hoverColor: FlartColors.transparent,
                    child: FDRow(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: 16,
                      children: [
                        for (final m in ribbonTickers)
                          FDRow(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 5,
                            cssStyle: const {'white-space': 'nowrap'},
                            children: [
                              FDText(m.symbol, style: small.copyWith(fontWeight: FontWeight.w600, color: p.textSecondary)),
                              FDText(_formatPrice(m.price), style: small.copyWith(fontFamily: AppFonts.display)),
                              FDText(
                                '${m.isPositive ? '▲' : '▼'} ${m.changePercent.abs().toStringAsFixed(2)}%',
                                style: small.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFamily: AppFonts.display,
                                  color: m.isPositive ? p.positive : p.negative,
                                ),
                              ),
                            ],
                          ),
                        FDText(
                          vm.isShowingSampleData ? 'SAMPLE' : 'DELAYED',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, letterSpacing: 0.08, color: p.textSubtle),
                        ),
                      ],
                    ),
                  ),
                FDInkWell(
                  onTap: () => vm.openEditionModal(),
                  hoverColor: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: FDContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: p.border, width: 1),
                    ),
                    child: FDRow(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        FDIcon(icon: 'public', size: 14, color: p.textMuted),
                        if (!isMobile)
                          FDText('${vm.selectedEdition} edition', style: small.copyWith(fontWeight: FontWeight.w500, color: p.textSecondary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _formatPrice(double price) {
    if (price >= 1000) {
      final whole = price.round().toString();
      final buf = StringBuffer();
      for (var i = 0; i < whole.length; i++) {
        if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
        buf.write(whole[i]);
      }
      return buf.toString();
    }
    return price < 10 ? price.toStringAsFixed(4) : price.toStringAsFixed(2);
  }
}

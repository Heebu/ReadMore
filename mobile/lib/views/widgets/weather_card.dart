import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/services/news_repository.dart';

/// Broadsheet Meteorological Bureau widget displaying live city weather and
/// 3-day outlook. Shows a loading or "unavailable" state instead of ever
/// inventing weather, plus a provider credit line.
class WeatherBureauCard extends StatelessWidget {
  final WeatherReport? report;
  final bool isLoading;
  final String city;
  final bool isDark;
  final VoidCallback? onTapChangeCity;

  const WeatherBureauCard({
    required this.report,
    required this.city,
    required this.isDark,
    this.isLoading = false,
    this.onTapChangeCity,
    super.key,
  });

  static String attributionFor(WeatherReport report) => report.isSample
      ? 'Sample weather — not a real forecast'
      : 'Weather: ${report.source}';

  String _iconForCode(String code) {
    final normalized = code.toLowerCase();
    if (normalized.contains('rain')) return '🌧️';
    if (normalized.contains('cloud')) return '⛅';
    if (normalized.contains('sun') || normalized.contains('clear')) return '☀️';
    return '🌤️';
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final weather = report?.weather;
    final station = weather?.stationCode.trim() ?? '';

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border.all(color: AppColors.rule(isDark)),
        borderRadius: BorderRadius.circular(2.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8.w,
            runSpacing: 4.h,
            children: [
              Text(
                station.isNotEmpty
                    ? 'WEATHER BUREAU • $station'
                    : 'WEATHER BUREAU',
                style: AppTypography.deskLabel(
                  fontSize: 9.5.sp.clamp(9, 11),
                  color: AppColors.textMuted,
                ),
              ),
              if (onTapChangeCity != null)
                InkWell(
                  onTap: onTapChangeCity,
                  child: Text(
                    'CHANGE CITY →',
                    style: AppTypography.deskLabel(
                      fontSize: 9.5.sp.clamp(9, 11),
                      color: ink,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 10.h),
          if (weather == null)
            Text(
              isLoading
                  ? 'Loading weather for $city…'
                  : 'Weather unavailable for $city right now.',
              style: AppTypography.uiSans(
                fontSize: 12.sp.clamp(11, 14),
                color: subInk,
              ),
            )
          else ...[
          Row(
            children: [
              Text(
                _iconForCode(weather.iconCode),
                style: TextStyle(fontSize: 28.sp.clamp(24, 34)),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weather.city.toUpperCase()} • ${weather.temperatureC.toStringAsFixed(0)}°C',
                      style: AppTypography.displayHeadline(
                        fontSize: 18.sp.clamp(16, 22),
                        color: ink,
                      ),
                    ),
                    Text(
                      '${weather.condition} · Humidity ${weather.humidity}% · Wind ${weather.windSpeedKmh.toStringAsFixed(0)} km/h'
                      '${weather.airQualityIndex > 0 ? ' · AQI ${weather.airQualityIndex}' : ''}',
                      style: AppTypography.uiSans(
                        fontSize: 11.sp.clamp(10, 13),
                        color: subInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (weather.forecast.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Divider(color: AppColors.rule(isDark)),
            SizedBox(height: 8.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: weather.forecast.take(3).map((day) {
                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        day.day.toUpperCase(),
                        style: AppTypography.deskLabel(
                          fontSize: 9.sp.clamp(8, 11),
                          color: AppColors.textMuted,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        '${day.temperatureC.toStringAsFixed(0)}°C',
                        style: AppTypography.deskLabel(
                          fontSize: 12.sp.clamp(11, 14),
                          color: ink,
                        ),
                      ),
                      Text(
                        day.condition,
                        style: AppTypography.uiSans(
                          fontSize: 9.5.sp.clamp(9, 11),
                          color: subInk,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          SizedBox(height: 8.h),
          Text(
            attributionFor(report!),
            style: AppTypography.uiSans(
              fontSize: 9.5.sp.clamp(9, 11),
              color: AppColors.textMuted,
            ),
          ),
          ],
        ],
      ),
    );
  }
}

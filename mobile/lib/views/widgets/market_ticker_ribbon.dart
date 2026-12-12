import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Scrolling Bourse & Commodity ticker card with sparkline graph.
class MarketQuoteCard extends StatelessWidget {
  final MarketTickerItem item;
  final bool isDark;

  const MarketQuoteCard({
    required this.item,
    required this.isDark,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final trendArrow = item.isPositive ? '▲' : '▼';
    final sign = item.changePercent >= 0 ? '+' : '';

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border.all(color: AppColors.rule(isDark)),
        borderRadius: BorderRadius.circular(2.r),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.symbol,
                  style: AppTypography.deskLabel(
                    fontSize: 11.5.sp.clamp(10.5, 13.5),
                    color: ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.name,
                  style: AppTypography.uiSans(
                    fontSize: 10.sp.clamp(9.5, 12),
                    color: subInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          SizedBox(width: 6.w),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 26.h,
              child: CustomPaint(
                painter: _SparklinePainter(
                  points: item.sparkline,
                  color: ink,
                ),
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Flexible(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  item.price >= 1000
                      ? item.price.toStringAsFixed(0)
                      : item.price.toStringAsFixed(2),
                  style: AppTypography.deskLabel(
                    fontSize: 12.sp.clamp(11, 14),
                    color: ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$trendArrow $sign${item.changePercent.toStringAsFixed(2)}%',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(8.5, 11.5),
                    color: subInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;

  const _SparklinePainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final minVal = points.reduce((a, b) => a < b ? a : b);
    final maxVal = points.reduce((a, b) => a > b ? a : b);
    final span = (maxVal - minVal).abs() < 0.001 ? 1.0 : (maxVal - minVal);

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final normalizedY = (points[i] - minVal) / span;
      final y = size.height - (normalizedY * (size.height - 4)) - 2;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}

/// Loading / unavailable / attribution line for market quotes. Never shows
/// invented prices: when [hasQuotes] is false it says so instead.
class MarketDataStatus extends StatelessWidget {
  final bool hasQuotes;
  final bool isLoading;
  final String? attribution;
  final bool isDark;

  const MarketDataStatus({
    required this.hasQuotes,
    required this.isLoading,
    required this.attribution,
    required this.isDark,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (!hasQuotes) {
      return Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: AppColors.paper(isDark),
          border: Border.all(color: AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Text(
          isLoading
              ? 'Loading market data…'
              : 'Market data unavailable right now.',
          style: AppTypography.uiSans(
            fontSize: 12.sp.clamp(11, 14),
            color: AppColors.inkSecondary(isDark),
          ),
        ),
      );
    }
    if (attribution == null) return const SizedBox.shrink();
    return Text(
      attribution!,
      style: AppTypography.uiSans(
        fontSize: 9.5.sp.clamp(9, 11),
        color: AppColors.textMuted,
      ),
    );
  }
}

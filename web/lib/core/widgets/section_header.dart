import 'package:flartdart/flartdart.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';

/// Newspaper section head: ink rule, red square, upper-case serif title, an optional
/// subtitle and an optional trailing widget (action, live status).
/// Slides in from the left on first paint.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final FlartColor accentColor;
  final bool isDarkMode;

  const SectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.accentColor = AppColors.primaryBlue,
    this.isDarkMode = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDarkMode);
    // The legacy default maps to fire red; use the mode-tuned accent for it.
    final accent = accentColor.toString() == AppColors.primaryBlue.toString() ? p.accent : accentColor;

    // Newspaper section head: heavy ink rule on top, hairline underneath.
    return FDContainer(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: p.rule, width: 3),
          bottom: BorderSide(color: p.border, width: 1),
        ),
      ),
      child: FDWrap(
        alignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        cssStyle: const {'width': '100%', 'max-width': '100%'},
        children: [
          Reveal(
            offsetY: 0,
            offsetX: -14,
            child: FDRow(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              cssStyle: const {'max-width': '100%', 'min-width': '0'},
              children: [
                FDContainer(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(color: accent),
                ),
                FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  cssStyle: const {'max-width': '100%', 'min-width': '0'},
                  children: [
                    FDText(
                      title.toUpperCase(),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        fontFamily: AppFonts.display,
                        height: 1.2,
                        letterSpacing: 0.06,
                        color: p.text,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const FDSizedBox(height: 3),
                      FDText(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                          fontFamily: AppFonts.body,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

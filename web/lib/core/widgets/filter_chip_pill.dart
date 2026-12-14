import 'package:flartdart/flartdart.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';

/// Rounded chip for categories, cities, sectors, sub-tabs and tags.
/// Selected chips fill fire red with a soft glow; the change animates
/// (FDAnimatedContainer) and chips nudge up on hover (`pill-` id CSS).
class FilterChipPill extends StatelessWidget {
  final String label;
  final String? iconOrEmoji;
  final String? badge;
  final bool isSelected;
  final VoidCallback onTap;
  final FlartColor activeColor;
  final bool isDarkMode;
  final EdgeInsets padding;

  const FilterChipPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.iconOrEmoji,
    this.badge,
    this.activeColor = AppColors.primaryBlue,
    this.isDarkMode = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDarkMode);
    final active = activeColor.toString() == AppColors.primaryBlue.toString() ? p.accent : activeColor;
    final fg = isSelected ? p.onAccent : p.textSecondary;
    final slug = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    return FDGestureDetector(
      onTap: onTap,
      child: FDContainer(
        id: 'pill-chip-$slug',
        margin: const EdgeInsets.only(right: 8),
        cssStyle: const {'cursor': 'pointer', 'flex': 'none'},
        child: FDAnimatedContainer(
          duration: AppMotion.medium,
          curve: Curves.fastOutSlowIn,
          padding: padding,
          decoration: BoxDecoration(
            color: isSelected ? active : p.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: isSelected ? active : p.border, width: 1),
            boxShadow: isSelected ? p.accentGlow : const [],
          ),
          child: FDRow(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 6,
            cssStyle: const {'white-space': 'nowrap'},
            children: [
              if (iconOrEmoji != null)
                // Material icon names (e.g. 'bolt') render as icons; anything else as text.
                RegExp(r'^[a-z_]+$').hasMatch(iconOrEmoji!)
                    ? FDIcon(icon: iconOrEmoji!, size: 16, color: isSelected ? p.onAccent : p.textMuted)
                    : FDText(
                        iconOrEmoji!,
                        style: TextStyle(fontSize: 13, color: isSelected ? p.onAccent : p.textMuted),
                      ),
              FDText(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  fontFamily: AppFonts.body,
                  color: fg,
                ),
              ),
              if (badge != null && badge != '0')
                FDContainer(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: isSelected ? const FlartColor('rgba(255, 255, 255, 0.22)') : p.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: FDText(
                    badge!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      color: isSelected ? p.onAccent : p.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

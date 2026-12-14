import 'package:flartdart/flartdart.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';

/// Empty / loading / offline state: an icon in a soft fire-red disc, a title,
/// a description and an optional fire-red action. Scales in on first paint.
///
/// Pass [isDarkMode] for exact palette colours; without it the title inherits
/// the page text colour and the rest uses tones that read in both modes.
class EmptyStateWidget extends StatelessWidget {
  final String emoji;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double verticalPadding;
  final bool? isDarkMode;

  const EmptyStateWidget({
    required this.emoji,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.verticalPadding = 60,
    this.isDarkMode,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final known = isDarkMode != null;
    final p = AppPalette.of(isDarkMode ?? false);

    return FDContainer(
      padding: EdgeInsets.symmetric(vertical: verticalPadding, horizontal: 16),
      child: FDCenter(
        child: Reveal(
          scale: 0.96,
          child: FDColumn(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              FDContainer(
                width: 84,
                height: 84,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: p.accentBorder, width: 1),
                ),
                child: FDText(emoji, style: const TextStyle(fontSize: 38)),
              ),
              const FDSizedBox(height: 20),
              FDText(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppFonts.display,
                  letterSpacing: -0.5,
                  color: known ? p.text : null,
                ),
              ),
              const FDSizedBox(height: 8),
              FDConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: FDText(
                  description,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontFamily: AppFonts.body,
                    height: 1.55,
                    color: known ? p.textMuted : AppColors.textMuted,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const FDSizedBox(height: 24),
                FireButton(
                  label: actionLabel!,
                  palette: p,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

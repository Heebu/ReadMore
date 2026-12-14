import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../theme/app_theme.dart';

/// Publisher line: favicon, source name, relative time, and optional read time
/// and category tag.
class ArticleMetaBar extends StatelessWidget {
  final NewsSource source;
  final String timestamp;
  final String? category;
  final int? readTimeMinutes;
  final bool isDarkMode;
  final bool isCompact;

  const ArticleMetaBar({
    required this.source,
    this.timestamp = '25m ago',
    this.category,
    this.readTimeMinutes,
    this.isDarkMode = true,
    this.isCompact = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDarkMode);
    final iconSize = isCompact ? 16.0 : 18.0;
    final fontSize = isCompact ? 12.0 : 13.0;
    final mutedStyle = TextStyle(
      fontSize: fontSize,
      fontFamily: AppFonts.body,
      color: p.textMuted,
    );

    Widget dot() => FDContainer(
          width: 3,
          height: 3,
          decoration: BoxDecoration(
            color: p.textSubtle,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        );

    return FDWrap(
      spacing: 7,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      cssStyle: const {'max-width': '100%'},
      children: [
        SourceAvatar(source: source, size: iconSize, isDarkMode: isDarkMode),
        FDText(
          source.name,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            fontFamily: AppFonts.body,
            color: p.text,
          ),
        ),
        dot(),
        FDText(timestamp, style: mutedStyle),
        if (readTimeMinutes != null) ...[
          dot(),
          FDText('$readTimeMinutes min read', style: mutedStyle),
        ],
        if (category != null)
          FDContainer(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: FDText(
              _sentence(category!),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: AppFonts.body,
                color: p.accent,
              ),
            ),
          ),
      ],
    );
  }

  static String _sentence(String s) {
    final t = s.replaceAll('_', ' ').trim();
    if (t.isEmpty) return t;
    return t[0].toUpperCase() + t.substring(1).toLowerCase();
  }
}

/// Round publisher favicon; falls back to the source's initial when the
/// source has no icon.
class SourceAvatar extends StatelessWidget {
  final NewsSource source;
  final double size;
  final bool isDarkMode;

  const SourceAvatar({required this.source, required this.isDarkMode, this.size = 16, super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDarkMode);
    final url = source.iconUrl;
    final hasIcon = url != null && url.isNotEmpty;
    final initial = source.name.trim().isEmpty ? '?' : source.name.trim()[0].toUpperCase();
    return FDContainer(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hasIcon ? p.surfaceAlt : p.inverse,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: hasIcon
          ? FDImage.network(url, width: size, height: size, fit: BoxFit.cover)
          : FDText(
              initial,
              style: TextStyle(
                fontSize: size * 0.55,
                fontWeight: FontWeight.w700,
                fontFamily: AppFonts.display,
                color: p.onInverse,
              ),
            ),
    );
  }
}

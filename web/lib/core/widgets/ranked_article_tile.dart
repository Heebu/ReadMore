import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import 'article_meta_bar.dart';

/// Numbered row for ranked lists (Most read, Trending). The #1 rank uses the
/// animated fire-gradient text; on hover the row gets a soft wash, the number
/// turns red and the headline nudges right.
class RankedArticleTile extends StatefulWidget {
  final int rank;
  final Article article;
  final NewsAppViewModel vm;

  const RankedArticleTile({
    required this.rank,
    required this.article,
    required this.vm,
    super.key,
  });

  @override
  State<RankedArticleTile> createState() => _RankedArticleTileState();
}

class _RankedArticleTileState extends State<RankedArticleTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final article = widget.article;
    final p = AppPalette.of(vm.isDarkMode);
    final rank = widget.rank;
    final rankFormatted = rank < 10 ? '0$rank' : '$rank';
    final numberStyle = <String, String>{
      'font-family': "'${AppFonts.display}', sans-serif",
      'font-size': '26px',
      'font-weight': '700',
      'line-height': '1',
      'letter-spacing': '-1px',
      'min-width': '36px',
      'display': 'inline-block',
    };

    return FDInkWell(
      onTap: () => vm.openArticleReader(article),
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      hoverColor: p.surfaceAlt,
      splashColor: p.accentSoft,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: FDContainer(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: FDRow(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // FlartDart text cannot clip a gradient, so #1 uses the
            // `rm-fire-text` class from index.html.
            rank == 1
                ? FDElement(
                    tag: 'span',
                    attributes: const {'class': 'rm-fire-text'},
                    styles: numberStyle,
                    textContent: rankFormatted,
                  )
                : FDElement(
                    tag: 'span',
                    styles: {
                      ...numberStyle,
                      'color': (_hover ? p.accent : p.textSubtle).toString(),
                      'transition': 'color 0.28s ease',
                    },
                    textContent: rankFormatted,
                  ),
            const FDSizedBox(width: 12),
            Expanded(
              child: FDAnimatedContainer(
                duration: AppMotion.medium,
                curve: Curves.fastOutSlowIn,
                padding: EdgeInsets.only(left: _hover ? 4 : 0),
                child: FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FDText(
                      article.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: AppFonts.display,
                        height: 1.35,
                        letterSpacing: -0.2,
                        color: p.text,
                      ),
                    ),
                    const FDSizedBox(height: 6),
                    FDRow(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: 6,
                      children: [
                        SourceAvatar(source: article.source, size: 14, isDarkMode: vm.isDarkMode),
                        FDText(
                          article.source.name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            fontFamily: AppFonts.body,
                            color: p.textSecondary,
                          ),
                        ),
                        FDText(
                          '· ${article.readTimeMinutes} min',
                          style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

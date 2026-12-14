import 'package:flartdart/flartdart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/motion_widgets.dart';
import 'package:news_models/news_models.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/article_meta_bar.dart';
import '../../../core/widgets/interaction_pill.dart';
import '../../../viewmodels/news_app_viewmodel.dart';

/// Hero spotlight card for the top lead headline.
class HeroSpotlightCard extends StatelessWidget {
  final Article article;
  final NewsAppViewModel vm;

  const HeroSpotlightCard({
    required this.article,
    required this.vm,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final isMobile = MediaQuery.of(context).isSmall;
    final isBookmarked = vm.isBookmarked(article.id);
    final isReadLater = vm.isReadLater(article.id);
    final hasImage = article.imageUrl != null && article.imageUrl!.isNotEmpty;
    final imageHeight = isMobile ? 260.0 : 420.0;
    final summary = article.summary.trim();

    // Category + read time chips, laid over the image (or at the top without one).
    final chips = FDRow(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        TagPill(article.category.toUpperCase(), palette: p, solid: true),
        FDContainer(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const FlartColor('rgba(0, 0, 0, 0.55)'),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          cssStyle: const {'backdrop-filter': 'blur(8px)'},
          child: FDRow(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              const FDIcon(icon: 'schedule', size: 13, color: FlartColors.white),
              FDText(
                '${article.readTimeMinutes} min read',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: FlartColors.white),
              ),
            ],
          ),
        ),
      ],
    );

    final title = FDText(
      article.title,
      style: TextStyle(
        fontSize: isMobile ? 24 : 34,
        fontWeight: FontWeight.w700,
        fontFamily: AppFonts.display,
        height: 1.15,
        letterSpacing: -0.025,
        color: hasImage ? FlartColors.white : p.text,
      ),
    );

    return Reveal(
      offsetY: 24,
      child: FDGestureDetector(
        onTap: () => vm.openArticleReader(article),
        child: FDContainer(
          id: 'hero-card-${article.id}',
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: p.border, width: 1),
            boxShadow: p.cardShadow,
          ),
          cssStyle: const {'width': '100%', 'min-width': '0', 'cursor': 'pointer', 'overflow': 'hidden'},
          child: FDColumn(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasImage)
                FDContainer(
                  height: imageHeight,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  cssStyle: const {'overflow': 'hidden'},
                  child: FDStack(
                    children: [
                      FDImage.network(
                        article.imageUrl!,
                        height: imageHeight,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        cssStyle: {'width': '100%', 'height': '${imageHeight}px', 'object-fit': 'cover', 'display': 'block'},
                      ),
                      // Dark fade so the headline stays readable on any photo.
                      FDPositioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: const FDContainer(
                          decoration: BoxDecoration(
                            gradient: Gradient(
                              colors: [FlartColor('rgba(0,0,0,0)'), FlartColor('rgba(0,0,0,0.15)'), FlartColor('rgba(0,0,0,0.85)')],
                              direction: 'to bottom',
                            ),
                          ),
                        ),
                      ),
                      FDPositioned(top: isMobile ? 14 : 20, left: isMobile ? 14 : 20, child: chips),
                      FDPositioned(
                        left: isMobile ? 16 : 28,
                        right: isMobile ? 16 : 28,
                        bottom: isMobile ? 16 : 26,
                        child: Reveal(index: 2, offsetY: 16, child: title),
                      ),
                    ],
                  ),
                ),
              FDContainer(
                padding: EdgeInsets.fromLTRB(isMobile ? 16 : 28, isMobile ? 16 : 22, isMobile ? 16 : 28, isMobile ? 16 : 24),
                cssStyle: const {'min-width': '0'},
                child: FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    if (!hasImage) chips,
                    ArticleMetaBar(
                      source: article.source,
                      timestamp: formatRelativeTime(article.publishedAt),
                      isDarkMode: vm.isDarkMode,
                    ),
                    if (!hasImage) title,
                    if (summary.isNotEmpty && summary.toLowerCase() != 'null')
                      FDText(
                        summary,
                        style: TextStyle(fontSize: isMobile ? 14 : 16, fontFamily: AppFonts.body, height: 1.6, color: p.textMuted),
                      ),
                    FDWrap(
                      alignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      cssStyle: const {'width': '100%'},
                      children: [
                        FDWrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            InteractionPill(
                              icon: isBookmarked ? 'bookmark' : 'bookmark_border',
                              label: isBookmarked ? 'Saved' : 'Save',
                              color: isBookmarked ? p.accent : p.textMuted,
                              onTap: () => vm.toggleBookmark(article.id),
                              isDarkMode: vm.isDarkMode,
                            ),
                            InteractionPill(
                              icon: 'schedule',
                              label: isReadLater ? 'In queue' : 'Read later',
                              color: isReadLater ? p.accent : p.textMuted,
                              onTap: () => vm.toggleReadLater(article.id),
                              isDarkMode: vm.isDarkMode,
                            ),
                          ],
                        ),
                        FireButton(
                          label: 'Read story',
                          icon: 'arrow_forward',
                          palette: p,
                          dense: true,
                          onPressed: () => vm.openArticleReader(article),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

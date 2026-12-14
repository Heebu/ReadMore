import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import '../utils/time_formatter.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'article_meta_bar.dart';
import 'interaction_pill.dart';

/// Story card: cover image (zooms on hover), category tag, read time,
/// publisher line, headline, summary and Save / Later / Like actions.
/// The whole card lifts with a fire-red edge on hover ([HoverLift]).
class ArticleCard extends StatelessWidget {
  final Article article;
  final NewsAppViewModel vm;
  final bool showSummary;
  final double imageHeight;

  const ArticleCard({
    required this.article,
    required this.vm,
    this.showSummary = true,
    this.imageHeight = 180,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final isBookmarked = vm.isBookmarked(article.id);
    final isReadLater = vm.isReadLater(article.id);
    final isLiked = vm.isLiked(article.id);

    return FDContainer(
      id: 'card-${article.id}',
      margin: const EdgeInsets.only(bottom: 20),
      cssStyle: const {
        'width': '100%',
        'max-width': '100%',
        'min-width': '0',
        'box-sizing': 'border-box',
        'overflow-wrap': 'break-word',
      },
      child: HoverLift(
        palette: p,
        radius: AppRadius.lg,
        onTap: () => vm.openArticleReader(article),
        child: FDColumn(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (article.imageUrl != null)
              FDStack(
                children: [
                  FDContainer(
                    height: imageHeight,
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    color: p.surfaceAlt,
                    child: FDImage.network(
                      article.imageUrl!,
                      height: imageHeight,
                      fit: BoxFit.cover,
                      cssStyle: {
                        'width': '100%',
                        'height': '${imageHeight}px',
                        'object-fit': 'cover',
                        'display': 'block',
                      },
                    ),
                  ),
                  FDPositioned(
                    top: 12,
                    left: 12,
                    child: TagPill(_label(article.category), palette: p, solid: true),
                  ),
                  FDPositioned(
                    top: 12,
                    right: 12,
                    child: ImageChip(icon: 'schedule', text: '${article.readTimeMinutes} min'),
                  ),
                ],
              ),
            FDContainer(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (article.imageUrl == null) ...[
                    TagPill(_label(article.category), palette: p),
                    const FDSizedBox(height: 10),
                  ],
                  ArticleMetaBar(
                    source: article.source,
                    timestamp: formatRelativeTime(article.publishedAt),
                    isDarkMode: vm.isDarkMode,
                    isCompact: true,
                  ),
                  const FDSizedBox(height: 10),
                  FDText(
                    article.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      height: 1.3,
                      letterSpacing: -0.35,
                      color: p.text,
                    ),
                  ),
                  if (showSummary) ...[
                    const FDSizedBox(height: 8),
                    FDText(
                      article.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontFamily: AppFonts.body,
                        height: 1.55,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                  const FDSizedBox(height: 16),
                  FDWrap(
                    alignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    cssStyle: const {'width': '100%', 'max-width': '100%'},
                    children: [
                      FDWrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          InteractionPill(
                            id: 'pill-save-${article.id}',
                            icon: isBookmarked ? 'bookmark' : 'bookmark_border',
                            label: isBookmarked ? 'Saved' : 'Save',
                            color: p.accent,
                            isActive: isBookmarked,
                            onTap: () => vm.toggleBookmark(article.id),
                            isDarkMode: vm.isDarkMode,
                          ),
                          InteractionPill(
                            id: 'pill-later-${article.id}',
                            icon: 'schedule',
                            label: isReadLater ? 'Queued' : 'Later',
                            color: p.accent,
                            isActive: isReadLater,
                            onTap: () => vm.toggleReadLater(article.id),
                            isDarkMode: vm.isDarkMode,
                          ),
                        ],
                      ),
                      LikeButton(
                        count: article.likeCount + (isLiked ? 1 : 0),
                        isLiked: isLiked,
                        palette: p,
                        onTap: () => vm.toggleLike(article.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _label(String category) {
    final t = category.replaceAll('_', ' ').trim();
    if (t.isEmpty) return 'News';
    return t[0].toUpperCase() + t.substring(1).toLowerCase();
  }
}

/// Heart + count. The heart pops and tilts when liked (AnimatedScale +
/// AnimatedRotation); the count turns fire red.
class LikeButton extends StatelessWidget {
  final int count;
  final bool isLiked;
  final AppPalette palette;
  final VoidCallback onTap;

  const LikeButton({
    required this.count,
    required this.isLiked,
    required this.palette,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final color = isLiked ? p.accent : p.textMuted;
    return InkGuard(
      onTap: onTap,
      label: isLiked ? 'Unlike' : 'Like',
      child: FDContainer(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 5,
          children: [
            AnimatedRotation(
              turns: isLiked ? -0.04 : 0,
              duration: AppMotion.medium,
              curve: Curves.bounceOut,
              child: AnimatedScale(
                scale: isLiked ? 1.25 : 1.0,
                duration: AppMotion.medium,
                curve: Curves.bounceOut,
                child: FDIcon(icon: isLiked ? 'favorite' : 'favorite_border', size: 17, color: color),
              ),
            ),
            FDText(
              '$count',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFamily: AppFonts.display,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small frosted chip that sits on top of a cover image (read time, badges).
/// Always light-on-dark so it stays legible over any photo. The blur is CSS
/// (`backdrop-filter`) since FlartDart has no blur parameter on containers.
class ImageChip extends StatelessWidget {
  final String text;
  final String? icon;

  const ImageChip({required this.text, this.icon, super.key});

  @override
  Widget build(BuildContext context) {
    const fg = FlartColor('#FFFFFF');
    return FDContainer(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const FlartColor('rgba(10, 10, 10, 0.55)'),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      cssStyle: const {
        'backdrop-filter': 'blur(8px)',
        '-webkit-backdrop-filter': 'blur(8px)',
      },
      child: FDRow(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 4,
        children: [
          if (icon != null) FDIcon(icon: icon, size: 13, color: fg),
          FDText(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFamily: AppFonts.body,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

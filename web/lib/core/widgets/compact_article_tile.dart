import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import '../utils/time_formatter.dart';
import 'article_meta_bar.dart';
import 'interaction_pill.dart';

/// Horizontal story tile for sidebars, coverage clusters and compact lists:
/// text on the left, optional square thumbnail on the right, quick Save /
/// Later icon toggles. Lifts on hover.
class CompactArticleTile extends StatelessWidget {
  final Article article;
  final NewsAppViewModel vm;
  final bool showThumbnail;
  final bool showSummary;

  const CompactArticleTile({
    required this.article,
    required this.vm,
    this.showThumbnail = true,
    this.showSummary = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final isBookmarked = vm.isBookmarked(article.id);
    final isReadLater = vm.isReadLater(article.id);

    Widget iconToggle({
      required String icon,
      required bool active,
      required String label,
      required VoidCallback onTap,
    }) {
      return InkGuard(
        onTap: onTap,
        label: label,
        child: FDAnimatedContainer(
          duration: AppMotion.medium,
          curve: Curves.fastOutSlowIn,
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? p.accentSoft : p.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: AnimatedScale(
            scale: active ? 1.15 : 1.0,
            duration: AppMotion.medium,
            curve: Curves.bounceOut,
            child: FDIcon(icon: icon, size: 15, color: active ? p.accent : p.textMuted),
          ),
        ),
      );
    }

    return FDContainer(
      id: 'compact-card-${article.id}',
      margin: const EdgeInsets.only(bottom: 12),
      cssStyle: const {
        'width': '100%',
        'max-width': '100%',
        'min-width': '0',
        'box-sizing': 'border-box',
        'overflow-wrap': 'break-word',
      },
      child: HoverLift(
        palette: p,
        lift: 3,
        radius: AppRadius.md,
        padding: const EdgeInsets.all(14),
        onTap: () => vm.openArticleReader(article),
        child: FDRow(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ArticleMetaBar(
                    source: article.source,
                    timestamp: formatRelativeTime(article.publishedAt),
                    readTimeMinutes: article.readTimeMinutes,
                    isDarkMode: vm.isDarkMode,
                    isCompact: true,
                  ),
                  const FDSizedBox(height: 8),
                  FDText(
                    article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      height: 1.35,
                      letterSpacing: -0.25,
                      color: p.text,
                    ),
                  ),
                  if (showSummary) ...[
                    const FDSizedBox(height: 4),
                    FDText(
                      article.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: AppFonts.body,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                  const FDSizedBox(height: 10),
                  FDRow(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      iconToggle(
                        icon: isBookmarked ? 'bookmark' : 'bookmark_border',
                        active: isBookmarked,
                        label: isBookmarked ? 'Remove from saved' : 'Save',
                        onTap: () => vm.toggleBookmark(article.id),
                      ),
                      iconToggle(
                        icon: 'schedule',
                        active: isReadLater,
                        label: isReadLater ? 'Remove from read later' : 'Read later',
                        onTap: () => vm.toggleReadLater(article.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (showThumbnail && article.imageUrl != null) ...[
              const FDSizedBox(width: 14),
              FDContainer(
                width: 84,
                height: 84,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.md - 4),
                ),
                child: FDImage.network(
                  article.imageUrl!,
                  width: 84,
                  height: 84,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

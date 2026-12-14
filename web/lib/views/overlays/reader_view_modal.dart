import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import 'package:news_models/news_models.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/article_helper.dart';
import '../../core/utils/time_formatter.dart';
import '../../core/utils/web_dom_helper.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/audio_waveform_visualizer.dart';
import '../../core/widgets/compact_article_tile.dart';
import '../../core/widgets/interaction_pill.dart';
import '../../viewmodels/news_app_viewmodel.dart';

/// Full-screen Reader View modal with font scaling (A- / A+), TTS audio narration,
/// dynamic editorial takeaways, multi-paragraph reading, full-story continuation,
/// related dispatches, keyboard navigation, dialog accessibility, and community comments.
class ReaderViewModal extends StatefulWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const ReaderViewModal({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  State<ReaderViewModal> createState() => _ReaderViewModalState();
}

class _ReaderViewModalState extends State<ReaderViewModal> {
  Object? _keySub;

  /// Comment whose "Report" reason picker is open.
  String? _reportingCommentId;

  /// Comment awaiting delete confirmation.
  String? _confirmDeleteCommentId;

  @override
  void initState() {
    super.initState();
    _keySub = addWindowKeyDownListener((key, isInputFocused) {
      if (key == 'Escape') {
        widget.vm.closeReaderModal();
      } else if (!isInputFocused && key == 'ArrowRight') {
        widget.vm.nextArticle();
      } else if (!isInputFocused && key == 'ArrowLeft') {
        widget.vm.prevArticle();
      }
    });
    focusElementById('reader-modal-dialog');
  }

  @override
  void didUpdateWidget(ReaderViewModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.vm.activeReadingArticle?.id != oldWidget.vm.activeReadingArticle?.id) {
      focusElementById('reader-modal-dialog');
    }
  }

  @override
  void dispose() {
    removeWindowKeyDownListener(_keySub);
    _keySub = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final isMobile = widget.isMobile;
    final article = vm.activeReadingArticle;
    if (article == null) return const FDSizedBox.shrink();

    final isBookmarked = vm.isBookmarked(article.id);
    final isReadLater = vm.isReadLater(article.id);
    final isLiked = vm.isLiked(article.id);
    final totalLikes = article.likeCount + (isLiked ? 1 : 0);
    final takeaways = buildArticleTakeaways(article);
    final paragraphs = splitArticleParagraphs(article);
    final showContinuation = isArticleExcerpt(article);
    final relatedArticles = vm.relatedArticlesFor(article, limit: 3);

    return FDGestureDetector(
      onSwipeLeft: () => vm.nextArticle(),
      onSwipeRight: () => vm.prevArticle(),
      child: FDContainer(
        onClick: () => vm.closeReaderModal(),
        decoration: const BoxDecoration(color: FlartColor('rgba(0, 0, 0, 0.85)')),
        cssStyle: const {
          'position': 'fixed',
          'top': '0',
          'left': '0',
          'right': '0',
          'bottom': '0',
          'z-index': '1000',
          'overflow-y': 'auto',
        },
        child: FDStack(
          clipBehavior: Clip.none,
          cssStyle: const {
            'width': '100%',
            'height': 'auto',
            'min-height': '100%',
          },
          children: [
            FDCenter(
              cssStyle: const {
                'height': 'auto',
                'min-height': '100%',
                'align-items': 'safe center',
                'padding': '0',
                'box-sizing': 'border-box',
              },
              child: FDElement(
                tag: 'div',
                id: 'reader-modal-dialog',
                attributes: {
                  'role': 'dialog',
                  'aria-modal': 'true',
                  'aria-label': article.title,
                  'tabindex': '-1',
                },
                styles: {
                  'outline': 'none',
                  'box-sizing': 'border-box',
                  'width': isMobile ? 'calc(100% - 16px)' : 'min(860px, calc(100% - 48px))',
                  'max-width': 'calc(100vw - 16px)',
                  'min-width': '0',
                  'margin': isMobile ? '8px auto' : '24px auto',
                  'cursor': 'default',
                },
                events: {
                  'click': (dynamic e) => stopEventPropagation(e),
                },
                children: [
                  FDContainer(
                    decoration: BoxDecoration(
                      color: AppPalette.of(vm.isDarkMode).bg,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(
                        color: AppPalette.of(vm.isDarkMode).borderStrong,
                        width: 1,
                      ),
                      boxShadow: const [
                        BoxShadow(color: FlartColor('rgba(0, 0, 0, 0.6)'), blurRadius: 40, offset: Offset(0, 16)),
                      ],
                    ),
                    cssStyle: const {
                      'width': '100%',
                      'max-width': '100%',
                      'min-width': '0',
                      'box-sizing': 'border-box',
                    },
                    child: FDConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860, maxHeight: 880),
                      cssStyle: const {
                        'width': '100%',
                        'max-width': '100%',
                        'min-width': '0',
                      },
                      child: FDSingleChildScrollView(
                        cssStyle: {
                          'max-height': isMobile ? 'calc(100vh - 20px)' : 'calc(100vh - 56px)',
                        },
                        child: FDContainer(
                          padding: EdgeInsets.all(isMobile ? 16 : 36),
                          cssStyle: const {
                            'width': '100%',
                            'max-width': '100%',
                            'min-width': '0',
                            'box-sizing': 'border-box',
                            'overflow-wrap': 'break-word',
                          },
                          child: FDColumn(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            cssStyle: const {'width': '100%', 'min-width': '0', 'max-width': '100%'},
                            children: [
                              // Top Monochrome Reading Progress Bar
                              FDContainer(
                                height: 3,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: vm.isDarkMode
                                      ? const FlartColor('rgba(255, 255, 255, 0.08)')
                                      : const FlartColor('#E2DED2'),
                                  borderRadius: BorderRadius.circular(1),
                                ),
                                child: FDAlign(
                                  alignment: Alignment.centerLeft,
                                  child: FDContainer(
                                    height: 3,
                                    cssStyle: {
                                      'width': '${vm.totalArticlesCount > 0 ? (((vm.activeArticleIndex + 1) / vm.totalArticlesCount) * 100).clamp(10, 100).toInt() : 65}%',
                                      'background': vm.isDarkMode
                                          ? 'linear-gradient(90deg, #FFFFFF, #888888)'
                                          : 'linear-gradient(90deg, #111111, #555555)',
                                      'border-radius': '1px',
                                    },
                                  ),
                                ),
                              ),
                              const FDSizedBox(height: 14),

                              // Top Modal Toolbar: Category, Article Flip Counter, Font Size, Close
                              FDRow(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                cssStyle: const {'width': '100%', 'max-width': '100%', 'min-width': '0'},
                                children: [
                                  Expanded(
                                    child: FDWrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      cssStyle: const {'min-width': '0', 'max-width': '100%'},
                                      children: [
                                      FDContainer(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                          border: Border.all(
                                            color: AppPalette.of(vm.isDarkMode).borderStrong,
                                            width: 1,
                                          ),
                                        ),
                                        child: FDText(
                                          article.category.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            fontFamily: AppFonts.display,
                                            letterSpacing: 0.08,
                                            color: AppPalette.of(vm.isDarkMode).inverse,
                                          ),
                                        ),
                                      ),
                                      // Article Index Counter with quick arrow flips
                                      if (vm.activeArticleIndex >= 0 && vm.totalArticlesCount > 0)
                                        FDContainer(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                            borderRadius: BorderRadius.circular(AppRadius.sm),
                                            border: Border.all(
                                              color: AppPalette.of(vm.isDarkMode).borderStrong,
                                              width: 1,
                                            ),
                                          ),
                                          child: FDRow(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              FDGestureDetector(
                                                onTap: () => vm.prevArticle(),
                                                child: FDIcon(
                                                  icon: FDIcons.arrow_back,
                                                  size: 12,
                                                  color: AppPalette.of(vm.isDarkMode).inverse,
                                                ),
                                              ),
                                              const FDSizedBox(width: 6),
                                              FDText(
                                                '${vm.activeArticleIndex + 1} OF ${vm.totalArticlesCount}',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  fontFamily: AppFonts.display,
                                                  color: AppPalette.of(vm.isDarkMode).inverse,
                                                ),
                                              ),
                                              const FDSizedBox(width: 6),
                                              FDGestureDetector(
                                                onTap: () => vm.nextArticle(),
                                                child: FDIcon(
                                                  icon: FDIcons.arrow_forward,
                                                  size: 12,
                                                  color: AppPalette.of(vm.isDarkMode).inverse,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      FDText(
                                        '${article.readTimeMinutes} min read',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontFamily: AppFonts.display,
                                          color: AppPalette.of(vm.isDarkMode).textMuted,
                                        ),
                                      ),
                                    ],
                                    ),
                                  ),
                                  const FDSizedBox(width: 8),
                                  FDRow(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    cssStyle: const {'flex-shrink': '0'},
                                    children: [
                                      // Font Size Controls (A- / A+)
                                      FDGestureDetector(
                                        onTap: () => vm.decreaseReaderFontSize(),
                                        child: FDContainer(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                            borderRadius: BorderRadius.circular(AppRadius.sm),
                                            border: Border.all(
                                              color: AppPalette.of(vm.isDarkMode).borderStrong,
                                              width: 1,
                                            ),
                                          ),
                                          child: const FDText(
                                            'A-',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, fontFamily: AppFonts.display),
                                          ),
                                        ),
                                      ),
                                      const FDSizedBox(width: 6),
                                      FDGestureDetector(
                                        onTap: () => vm.increaseReaderFontSize(),
                                        child: FDContainer(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                            borderRadius: BorderRadius.circular(AppRadius.sm),
                                            border: Border.all(
                                              color: AppPalette.of(vm.isDarkMode).borderStrong,
                                              width: 1,
                                            ),
                                          ),
                                          child: const FDText(
                                            'A+',
                                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, fontFamily: AppFonts.display),
                                          ),
                                        ),
                                      ),
                                      const FDSizedBox(width: 12),
                                      FDGestureDetector(
                                        key: const ValueKey('reader-close-btn'),
                                        onTap: () => vm.closeReaderModal(),
                                        child: const FDIcon(
                                          icon: FDIcons.close,
                                          size: 22,
                                          color: FlartColors.grey,
                                          semanticLabel: 'Close reader',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const FDSizedBox(height: 18),

                              // Title in Playfair Display Serif
                              FDText(
                                article.title,
                                style: TextStyle(
                                  fontSize: isMobile ? 22 : 30,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: AppFonts.display,
                                  letterSpacing: -0.02,
                                  height: 1.25,
                                  color: AppPalette.of(vm.isDarkMode).text,
                                ),
                              ),
                              const FDSizedBox(height: 14),

                              // Source & Accurate Relative Timestamp
                              FDWrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                cssStyle: const {'width': '100%', 'max-width': '100%'},
                                children: [
                                  FDImage.network(
                                    article.source.iconUrl,
                                    width: 18,
                                    height: 18,
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    fit: BoxFit.cover,
                                  ),
                                  FDText(
                                    article.source.name,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: AppFonts.display,
                                      color: AppPalette.of(vm.isDarkMode).inverse,
                                    ),
                                  ),
                                  FDText(
                                    '• ${formatRelativeTime(article.publishedAt)} • Syndicated Press Desk',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: AppFonts.body,
                                      color: AppPalette.of(vm.isDarkMode).textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const FDSizedBox(height: 20),

                              // Image
                              if (article.imageUrl != null)
                                FDContainer(
                                  margin: const EdgeInsets.only(bottom: 20),
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(
                                      color: AppPalette.of(vm.isDarkMode).border,
                                      width: 1,
                                    ),
                                  ),
                                  child: FDImage.network(
                                    article.imageUrl!,
                                    height: isMobile ? 210 : 380,
                                    fit: BoxFit.cover,
                                    cssStyle: {
                                      'width': '100%',
                                      'height': '${isMobile ? 210 : 380}px',
                                      'object-fit': 'cover',
                                      'display': 'block',
                                    },
                                  ),
                                ),

                              // TTS Audio Player Bar in Broadsheet Dispatch Styling
                              FDContainer(
                                padding: EdgeInsets.all(isMobile ? 12 : 14),
                                decoration: BoxDecoration(
                                  color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  border: Border.all(
                                    color: AppPalette.of(vm.isDarkMode).borderStrong,
                                    width: 1,
                                  ),
                                ),
                                child: FDRow(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: FDRow(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          FDGestureDetector(
                                            onTap: () => vm.toggleAudioPlaying(),
                                            child: FDContainer(
                                              width: 32,
                                              height: 32,
                                              cssStyle: const {'flex-shrink': '0'},
                                              decoration: BoxDecoration(
                                                color: AppPalette.of(vm.isDarkMode).inverse,
                                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                              ),
                                              child: FDCenter(
                                                child: FDIcon(
                                                  icon: vm.isAudioPlaying ? FDIcons.pause : FDIcons.play_arrow,
                                                  size: 16,
                                                  color: AppPalette.of(vm.isDarkMode).onInverse,
                                                  semanticLabel: vm.isAudioPlaying ? 'Pause narration' : 'Play narration',
                                                ),
                                              ),
                                            ),
                                          ),
                                          const FDSizedBox(width: 10),
                                          Expanded(
                                            child: FDColumn(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                FDText(
                                                  vm.isAudioPlaying
                                                      ? 'Playing audio…'
                                                      : 'Listen · ${article.readTimeMinutes} min',
                                                  style: TextStyle(
                                                    fontSize: isMobile ? 10 : 11,
                                                    fontWeight: FontWeight.w900,
                                                    fontFamily: AppFonts.display,
                                                    letterSpacing: 0.06,
                                                    color: AppPalette.of(vm.isDarkMode).inverse,
                                                  ),
                                                ),
                                                FDText(
                                                  'Audio narration · ${(vm.audioProgress * 100).toInt()}%',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontFamily: AppFonts.body,
                                                    fontStyle: FontStyle.italic,
                                                    color: AppPalette.of(vm.isDarkMode).textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (!isMobile) ...[
                                            const FDSizedBox(width: 14),
                                            AudioWaveformVisualizer(
                                              isPlaying: vm.isAudioPlaying,
                                              color: AppPalette.of(vm.isDarkMode).inverse,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const FDSizedBox(width: 8),
                                    FDGestureDetector(
                                      onTap: () => vm.cycleAudioSpeed(),
                                      child: FDContainer(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppPalette.of(vm.isDarkMode).border,
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                        ),
                                        child: FDText(
                                          '${vm.audioSpeed}x',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            fontFamily: AppFonts.display,
                                            color: AppPalette.of(vm.isDarkMode).inverse,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const FDSizedBox(height: 20),

                              // Dynamic Article-Specific Key Takeaways Box
                              FDContainer(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  border: Border.all(
                                    color: AppPalette.of(vm.isDarkMode).borderStrong,
                                    width: 1,
                                  ),
                                ),
                                child: FDColumn(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FDText(
                                      'Key takeaways',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        fontFamily: AppFonts.display,
                                        letterSpacing: 0.1,
                                        color: AppPalette.of(vm.isDarkMode).inverse,
                                      ),
                                    ),
                                    const FDSizedBox(height: 10),
                                    ...takeaways.map(
                                      (bullet) => FDPadding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: FDText(
                                          '• $bullet',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontFamily: AppFonts.body,
                                            height: 1.5,
                                            color: AppPalette.of(vm.isDarkMode).textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const FDSizedBox(height: 24),

                              // Multi-Paragraph Article Content in serif body type
                              FDColumn(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: paragraphs.map((p) {
                                  return FDPadding(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    child: FDText(
                                      p,
                                      style: TextStyle(
                                        fontSize: vm.readerFontSize,
                                        fontFamily: AppFonts.body,
                                        height: 1.75,
                                        color: AppPalette.of(vm.isDarkMode).textSecondary,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),

                              // Full-Story Continuation Callout when article is a syndicated RSS excerpt
                              if (showContinuation) ...[
                                const FDSizedBox(height: 8),
                                FDContainer(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(
                                      color: AppPalette.of(vm.isDarkMode).borderStrong,
                                      width: 1,
                                    ),
                                  ),
                                  child: FDWrap(
                                    alignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    spacing: 12,
                                    runSpacing: 12,
                                    cssStyle: const {'width': '100%', 'max-width': '100%'},
                                    children: [
                                      FDContainer(
                                        cssStyle: const {'min-width': '0', 'max-width': '100%', 'flex': '1 1 220px'},
                                        child: FDColumn(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            FDText(
                                              'Want the full story?',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                fontFamily: AppFonts.display,
                                                letterSpacing: 0.08,
                                                color: AppPalette.of(vm.isDarkMode).inverse,
                                              ),
                                            ),
                                            const FDSizedBox(height: 4),
                                            FDText(
                                              'This is a preview from ${article.source.name}. Read the complete article on their site.',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontFamily: AppFonts.body,
                                                color: AppPalette.of(vm.isDarkMode).textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      FDContainer(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryBlue,
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                        ),
                                        child: FDLinkText(
                                          text: 'Read full story ↗',
                                          url: article.originalUrl,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            fontFamily: AppFonts.display,
                                            letterSpacing: 0.08,
                                            color: FlartColors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const FDSizedBox(height: 24),

                              // Action Buttons Bar
                              FDWrap(
                                alignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 10,
                                cssStyle: const {'width': '100%', 'max-width': '100%'},
                                children: [
                                  FDWrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      InteractionPill(
                                        icon: FDIcons.favorite,
                                        label: isBookmarked ? 'Saved' : 'Bookmark',
                                        color: isBookmarked ? FlartColors.red : FlartColors.grey,
                                        onTap: () => vm.toggleBookmark(article.id),
                                        isDarkMode: vm.isDarkMode,
                                      ),
                                      InteractionPill(
                                        icon: FDIcons.hourglass,
                                        label: isReadLater ? 'In Queue' : 'Read Later',
                                        color: isReadLater ? FlartColors.amber : FlartColors.grey,
                                        onTap: () => vm.toggleReadLater(article.id),
                                        isDarkMode: vm.isDarkMode,
                                      ),
                                      InteractionPill(
                                        icon: FDIcons.star,
                                        label: '$totalLikes ${totalLikes == 1 ? 'Like' : 'Likes'}',
                                        color: isLiked ? FlartColors.amber : FlartColors.grey,
                                        onTap: () => vm.toggleLike(article.id),
                                        isDarkMode: vm.isDarkMode,
                                      ),
                                    ],
                                  ),
                                  FDContainer(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppPalette.of(vm.isDarkMode).accent,
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                    ),
                                    child: FDLinkText(
                                      text: 'Original source ↗',
                                      url: article.originalUrl,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        fontFamily: AppFonts.display,
                                        letterSpacing: 0.08,
                                        color: AppPalette.of(vm.isDarkMode).onAccent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const FDSizedBox(height: 32),

                              // Related / Read More Dispatches Section
                              if (relatedArticles.isNotEmpty) ...[
                                FDDivider(color: AppPalette.of(vm.isDarkMode).border),
                                const FDSizedBox(height: 22),
                                FDText(
                                  'Related stories',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: AppFonts.display,
                                    letterSpacing: 0.08,
                                    color: AppPalette.of(vm.isDarkMode).inverse,
                                  ),
                                ),
                                const FDSizedBox(height: 12),
                                FDColumn(
                                  children: relatedArticles.map((rel) {
                                    return CompactArticleTile(
                                      key: ValueKey('reader-related-${rel.id}'),
                                      article: rel,
                                      vm: vm,
                                      showThumbnail: true,
                                    );
                                  }).toList(),
                                ),
                                const FDSizedBox(height: 16),
                              ],

                              FDDivider(color: AppPalette.of(vm.isDarkMode).border),
                              const FDSizedBox(height: 24),

                              // Comments Section
                              _buildCommentsSection(article),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Floating Previous Article Side Pill (Desktop only)
            if (!isMobile)
              FDContainer(
                cssStyle: const {
                  'position': 'fixed',
                  'left': '20px',
                  'top': '50%',
                  'transform': 'translateY(-50%)',
                  'z-index': '1001',
                },
                child: FDElement(
                  tag: 'div',
                  events: {
                    'click': (dynamic e) => stopEventPropagation(e),
                  },
                  children: [
                    FDGestureDetector(
                      onTap: () => vm.prevArticle(),
                      child: FDContainer(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppPalette.of(vm.isDarkMode).surface,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: AppPalette.of(vm.isDarkMode).borderStrong,
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(color: FlartColor('rgba(0, 0, 0, 0.4)'), blurRadius: 16, offset: Offset(0, 4)),
                          ],
                        ),
                        child: FDRow(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FDIcon(
                              icon: FDIcons.arrow_back,
                              size: 14,
                              color: AppPalette.of(vm.isDarkMode).inverse,
                            ),
                            const FDSizedBox(width: 6),
                            FDText(
                              'PREV',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                fontFamily: AppFonts.display,
                                letterSpacing: 0.08,
                                color: AppPalette.of(vm.isDarkMode).inverse,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Floating Next Article Side Pill (Desktop only)
            if (!isMobile)
              FDContainer(
                cssStyle: const {
                  'position': 'fixed',
                  'right': '20px',
                  'top': '50%',
                  'transform': 'translateY(-50%)',
                  'z-index': '1001',
                },
                child: FDElement(
                  tag: 'div',
                  events: {
                    'click': (dynamic e) => stopEventPropagation(e),
                  },
                  children: [
                    FDGestureDetector(
                      onTap: () => vm.nextArticle(),
                      child: FDContainer(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppPalette.of(vm.isDarkMode).surface,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: AppPalette.of(vm.isDarkMode).borderStrong,
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(color: FlartColor('rgba(0, 0, 0, 0.4)'), blurRadius: 16, offset: Offset(0, 4)),
                          ],
                        ),
                        child: FDRow(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FDText(
                              'NEXT',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                fontFamily: AppFonts.display,
                                letterSpacing: 0.08,
                                color: AppPalette.of(vm.isDarkMode).inverse,
                              ),
                            ),
                            const FDSizedBox(width: 6),
                            FDIcon(
                              icon: FDIcons.arrow_forward,
                              size: 14,
                              color: AppPalette.of(vm.isDarkMode).inverse,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsSection(Article article) {
    final vm = widget.vm;

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FDText(
          'Comments (${vm.comments.length})',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            fontFamily: AppFonts.display,
            letterSpacing: 0.08,
            color: AppPalette.of(vm.isDarkMode).inverse,
          ),
        ),
        if (!vm.isAuthenticated) ...[
          const FDSizedBox(height: 6),
          FDGestureDetector(
            key: const ValueKey('reader-comment-signin-link'),
            onTap: () => vm.openSignInForComments(),
            child: const FDText(
              'Sign in to join the discussion',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryBlueLight,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ] else ...[
          const FDSizedBox(height: 6),
          FDText(
            'Posting as ${vm.currentUser.displayName}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
        const FDSizedBox(height: 14),

        // Add Comment Input (DOM-preserving AppTextField)
        FDRow(
          cssStyle: const {'width': '100%', 'max-width': '100%', 'min-width': '0'},
          children: [
            Expanded(
              child: AppTextField(
                key: ValueKey('reader-comment-input-${article.id}'),
                value: vm.newCommentDraft,
                placeholder: vm.isAuthenticated
                    ? 'Add a comment…'
                    : 'Sign in to join the discussion',
                ariaLabel: 'Add comment',
                backgroundColor: AppPalette.of(vm.isDarkMode).surface,
                borderColor: AppPalette.of(vm.isDarkMode).borderStrong,
                borderRadius: 2,
                onChanged: (val) => vm.setNewCommentDraft(val),
                onSubmitted: (_) => vm.postComment(),
              ),
            ),
            const FDSizedBox(width: 10),
            FDGestureDetector(
              onTap: () => vm.postComment(),
              child: FDContainer(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppPalette.of(vm.isDarkMode).accent,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: FDText(
                  vm.isAuthenticated ? (vm.isPostingComment ? 'Posting…' : 'Submit') : 'Sign in',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    fontFamily: AppFonts.display,
                    letterSpacing: 0.08,
                    color: AppPalette.of(vm.isDarkMode).onAccent,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (vm.commentStatusMessage != null) ...[
          const FDSizedBox(height: 8),
          FDText(
            vm.commentStatusMessage!,
            key: const ValueKey('reader-comment-status'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: vm.commentStatusIsError ? const FlartColor('#EF4444') : const FlartColor('#10B981'),
            ),
          ),
        ],
        const FDSizedBox(height: 20),

        // Existing Comments List
        if (vm.comments.isEmpty)
          const FDText(
            'No comments yet. Start the conversation above.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontStyle: FontStyle.italic),
          )
        else
          FDColumn(
            children: vm.comments.map((c) {
              return FDContainer(
                key: ValueKey('comment-${c.id}'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.of(vm.isDarkMode).surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: AppPalette.of(vm.isDarkMode).border,
                    width: 1,
                  ),
                ),
                child: FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FDWrap(
                      alignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      cssStyle: const {'width': '100%', 'max-width': '100%'},
                      children: [
                        FDWrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (c.avatarUrl.isNotEmpty)
                              FDImage.network(
                                c.avatarUrl,
                                width: 20,
                                height: 20,
                                borderRadius: BorderRadius.circular(AppRadius.sm),
                                fit: BoxFit.cover,
                              )
                            else
                              FDContainer(
                                decoration: BoxDecoration(
                                  color: AppPalette.of(vm.isDarkMode).inverse,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                cssStyle: const {
                                  'width': '20px',
                                  'height': '20px',
                                  'display': 'flex',
                                  'align-items': 'center',
                                  'justify-content': 'center',
                                },
                                child: FDText(
                                  c.author.isEmpty ? '?' : c.author.substring(0, 1).toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppPalette.of(vm.isDarkMode).onInverse,
                                  ),
                                ),
                              ),
                            FDText(
                              c.author,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                fontFamily: AppFonts.display,
                                color: AppPalette.of(vm.isDarkMode).inverse,
                              ),
                            ),
                            FDText(
                              c.timeAgo,
                              style: TextStyle(
                                fontSize: 11,
                                fontFamily: AppFonts.body,
                                color: AppPalette.of(vm.isDarkMode).textMuted,
                              ),
                            ),
                          ],
                        ),
                        FDGestureDetector(
                          onTap: () => vm.toggleCommentLike(c.id),
                          child: FDRow(
                            children: [
                              FDText(
                                '${c.likes}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontFamily: AppFonts.display,
                                  color: AppPalette.of(vm.isDarkMode).textMuted,
                                ),
                              ),
                              const FDSizedBox(width: 4),
                              FDIcon(
                                icon: FDIcons.favorite,
                                size: 13,
                                color: c.isLiked
                                    ? (AppPalette.of(vm.isDarkMode).inverse)
                                    : FlartColors.grey,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const FDSizedBox(height: 8),
                    FDText(
                      c.text,
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: AppFonts.body,
                        height: 1.5,
                        color: AppPalette.of(vm.isDarkMode).textSecondary,
                      ),
                    ),
                    ..._buildCommentActions(c),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  /// Delete (own comments / moderators) or Report (other readers' comments,
  /// signed-in only). Unsaved optimistic comments get no actions.
  List<Widget> _buildCommentActions(ArticleComment c) {
    final vm = widget.vm;
    final isPending = c.id.startsWith('c-');
    if (isPending) return const [];
    final canReport = !c.canDelete && vm.isAuthenticated;
    if (!c.canDelete && !canReport) return const [];

    final mutedColor = AppPalette.of(vm.isDarkMode).textMuted;
    Widget action(String label, String key, VoidCallback onTap, {FlartColor? color}) {
      return FDGestureDetector(
        key: ValueKey(key),
        onTap: onTap,
        child: FDText(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            fontFamily: AppFonts.display,
            letterSpacing: 0.06,
            color: color ?? mutedColor,
          ),
        ),
      );
    }

    final children = <Widget>[];
    if (c.canDelete) {
      if (_confirmDeleteCommentId == c.id) {
        children.addAll([
          FDText('Delete this comment?', style: TextStyle(fontSize: 10, color: mutedColor)),
          action('Yes, delete', 'comment-delete-confirm-${c.id}', () {
            setState(() => _confirmDeleteCommentId = null);
            vm.deleteComment(c.id);
          }, color: const FlartColor('#EF4444')),
          action('Cancel', 'comment-delete-cancel-${c.id}', () => setState(() => _confirmDeleteCommentId = null)),
        ]);
      } else {
        children.add(action('Delete', 'comment-delete-${c.id}', () => setState(() => _confirmDeleteCommentId = c.id)));
      }
    } else if (canReport) {
      if (_reportingCommentId == c.id) {
        children.add(FDText('Report as:', style: TextStyle(fontSize: 10, color: mutedColor)));
        for (final reason in const ['spam', 'abuse', 'other']) {
          children.add(action(reason.toUpperCase(), 'comment-report-$reason-${c.id}', () {
            setState(() => _reportingCommentId = null);
            vm.reportComment(c.id, reason: reason);
          }));
        }
        children.add(action('Cancel', 'comment-report-cancel-${c.id}', () => setState(() => _reportingCommentId = null)));
      } else {
        children.add(action('Report', 'comment-report-${c.id}', () => setState(() => _reportingCommentId = c.id)));
      }
    }

    return [
      const FDSizedBox(height: 8),
      FDWrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    ];
  }
}

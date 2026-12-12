import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/article_helper.dart';
import '../../core/utils/time_formatter.dart';
import '../../data/services/deep_link_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/reader_viewmodel.dart';
import '../modals/auth_sheet.dart';

/// Single printed broadsheet newspaper sheet showing masthead folio header,
/// article typography, Spoken Dispatch audio controls, Editorial Takeaways,
/// continuation link, and Reader Remarks.
class NewspaperPageSheet extends StatefulWidget {
  final Article article;
  final int pageNumber;
  final int totalPages;
  final bool isInteractivePrimary;
  final bool isRightPage;

  const NewspaperPageSheet({
    required this.article,
    required this.pageNumber,
    required this.totalPages,
    this.isInteractivePrimary = true,
    this.isRightPage = false,
    super.key,
  });

  @override
  State<NewspaperPageSheet> createState() => _NewspaperPageSheetState();
}

class _NewspaperPageSheetState extends State<NewspaperPageSheet> {
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _openSourceUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleOutcome(
    BuildContext context,
    CommentOutcome outcome,
  ) async {
    if (outcome.needsSignIn) {
      await AuthSheet.show(context);
      return;
    }
    final message = outcome.message;
    if (message != null && message.isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _onCommentAction(
    BuildContext context,
    ReaderViewModel reader,
    String commentId,
    String action,
  ) async {
    CommentOutcome outcome;
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete comment?'),
          content: const Text('This removes your comment for everyone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      outcome = await reader.deleteComment(commentId);
      if (outcome.ok) {
        outcome = const CommentOutcome(ok: true, message: 'Comment deleted.');
      }
    } else if (action.startsWith('report:')) {
      outcome = await reader.reportComment(
        commentId,
        action.substring('report:'.length),
      );
    } else {
      return;
    }
    if (context.mounted) await _handleOutcome(context, outcome);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final reader = context.watch<ReaderViewModel>();
    final isDark = auth.isDarkMode;
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    final article = widget.article;
    final paragraphs = splitArticleParagraphs(article);
    final takeaways = buildArticleTakeaways(article);
    final isExcerpt = isArticleExcerpt(article);
    final bookmarked = auth.isBookmarked(article.id);
    final readLater = auth.isReadLater(article.id);
    final liked = reader.isArticleLiked(article.id);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border.all(color: AppColors.rule(isDark)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 12,
            offset: Offset(widget.isRightPage ? 2 : -2, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Running Broadsheet Folio Line
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
            decoration: BoxDecoration(
              color: AppColors.paperSecondary(isDark),
              border: Border(
                bottom: BorderSide(color: AppColors.rule(isDark)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '[ ${article.category.toUpperCase()} DISPATCH ]',
                    style: AppTypography.deskLabel(
                      fontSize: 9.5.sp.clamp(8.5, 11.5),
                      color: ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  'SHEET ${widget.pageNumber} OF ${widget.totalPages}',
                  style: AppTypography.deskLabel(
                    fontSize: 9.5.sp.clamp(8.5, 11.5),
                    color: subInk,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${article.source.name.toUpperCase()} • ${formatRelativeTime(article.publishedAt).toUpperCase()} • ${article.readTimeMinutes}M READ',
                    style: AppTypography.deskLabel(
                      fontSize: 9.sp.clamp(8.5, 11),
                      color: subInk,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    article.title,
                    style: AppTypography.displayHeadline(
                      fontSize: 22.sp.clamp(19, 27),
                      color: ink,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Container(height: 1.5, color: ink),
                  SizedBox(height: 2),
                  Container(height: 0.7, color: ink),
                  SizedBox(height: 12.h),

                  if (article.imageUrl != null &&
                      article.imageUrl!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2.r),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          article.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: AppColors.ribbonBg(isDark),
                            alignment: Alignment.center,
                            child: Icon(Icons.newspaper, color: subInk),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),
                  ],

                  if (widget.isInteractivePrimary) ...[
                    // Spoken Dispatch Audio Narration Bar
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 10.w, vertical: 8.h),
                      margin: EdgeInsets.only(bottom: 12.h),
                      decoration: BoxDecoration(
                        color: AppColors.paperSecondary(isDark),
                        border: Border.all(color: AppColors.rule(isDark)),
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: reader.toggleNarration,
                            child: Container(
                              width: 30.w.clamp(28, 36),
                              height: 30.w.clamp(28, 36),
                              decoration: BoxDecoration(
                                color: ink,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                reader.isNarrating
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                size: 17,
                                color: isDark
                                    ? AppColors.inkBlack
                                    : AppColors.paperWhite,
                              ),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Text(
                              reader.isNarrating
                                  ? 'PLAYING SPOKEN DISPATCH...'
                                  : 'LISTEN TO SPOKEN DISPATCH (${article.readTimeMinutes}M)',
                              style: AppTypography.deskLabel(
                                fontSize: 9.5.sp.clamp(9, 11.5),
                                color: ink,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          InkWell(
                            onTap: reader.cycleNarrationSpeed,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 6.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.rule(isDark)),
                              ),
                              child: Text(
                                '${reader.narrationSpeed}x',
                                style: AppTypography.deskLabel(
                                  fontSize: 9.5.sp.clamp(9, 11.5),
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Editorial Memorandum & Takeaways
                  if (takeaways.isNotEmpty) ...[
                    Container(
                      padding: EdgeInsets.all(12.w),
                      margin: EdgeInsets.only(bottom: 14.h),
                      decoration: BoxDecoration(
                        color: AppColors.ribbonBg(isDark),
                        border: Border(
                          left: BorderSide(color: ink, width: 3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '✦ EDITORIAL MEMORANDUM & TAKEAWAYS',
                            style: AppTypography.deskLabel(
                              fontSize: 9.5.sp.clamp(9, 11.5),
                              color: ink,
                            ),
                          ),
                          SizedBox(height: 6.h),
                          ...takeaways.map((bullet) => Padding(
                                padding: EdgeInsets.only(bottom: 4.h),
                                child: Text(
                                  '• $bullet',
                                  style: AppTypography.editorialBody(
                                    fontSize:
                                        (reader.fontSize - 2).clamp(12.5, 19),
                                    color: ink,
                                    height: 1.45,
                                  ),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ],

                  // Multi-paragraph Editorial Column Copy with Drop-Cap Accent
                  ...paragraphs.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final para = entry.value;
                    if (idx == 0 && para.length > 2) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 12.h),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 7.w, vertical: 2.h),
                              margin: EdgeInsets.only(right: 8.w, top: 2.h),
                              decoration: BoxDecoration(
                                border: Border.all(color: ink, width: 1.2),
                              ),
                              child: Text(
                                para[0].toUpperCase(),
                                style: AppTypography.blackletterSeal(
                                  fontSize: 28.sp.clamp(24, 34),
                                  color: ink,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                para.substring(1),
                                style: AppTypography.editorialBody(
                                  fontSize: reader.fontSize,
                                  color: ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: Text(
                        para,
                        style: AppTypography.editorialBody(
                          fontSize: reader.fontSize,
                          color: ink,
                        ),
                      ),
                    );
                  }),

                  // Full Story Continuation Link
                  if (article.originalUrl.startsWith('http')) ...[
                    Container(
                      padding: EdgeInsets.all(12.w),
                      margin: EdgeInsets.only(top: 4.h, bottom: 12.h),
                      decoration: BoxDecoration(
                        color: AppColors.paperSecondary(isDark),
                        border: Border.all(color: AppColors.rule(isDark)),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          Text(
                            isExcerpt
                                ? 'Full dispatch continues at ${article.source.name}.'
                                : 'Primary source archive by ${article.source.name}.',
                            style: AppTypography.uiSans(
                              fontSize: 11.5.sp.clamp(10.5, 13),
                              color: subInk,
                            ),
                          ),
                          InkWell(
                            onTap: () => _openSourceUrl(article.originalUrl),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 10.w, vertical: 6.h),
                              color: ink,
                              child: Text(
                                'READ FULL STORY ↗',
                                style: AppTypography.deskLabel(
                                  fontSize: 9.5.sp.clamp(9, 11.5),
                                  color: isDark
                                      ? AppColors.inkBlack
                                      : AppColors.paperWhite,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (widget.isInteractivePrimary) ...[
                    Divider(color: AppColors.rule(isDark)),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: [
                        _ReaderActionPill(
                          icon: bookmarked
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          label: bookmarked ? 'Saved' : 'Bookmark',
                          isDark: isDark,
                          onTap: () => auth.toggleBookmark(article.id),
                        ),
                        _ReaderActionPill(
                          icon: Icons.hourglass_bottom,
                          label: readLater ? 'In Queue' : 'Read Later',
                          isDark: isDark,
                          onTap: () => auth.toggleReadLater(article.id),
                        ),
                        _ReaderActionPill(
                          icon: liked ? Icons.star : Icons.star_border,
                          label:
                              '${article.likeCount} ${article.likeCount == 1 ? 'Like' : 'Likes'}',
                          isDark: isDark,
                          onTap: reader.toggleLikeActiveArticle,
                        ),
                        _ReaderActionPill(
                          icon: Icons.link,
                          label: 'Copy Link',
                          isDark: isDark,
                          onTap: () async {
                            final uri =
                                DeepLinkService.articleWebUri(article.id);
                            await Clipboard.setData(ClipboardData(text: uri));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Deep link copied: $uri'),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Community Reader Remarks
                    Text(
                      'READER DISPATCHES & REMARKS (${reader.comments.length})',
                      style: AppTypography.deskLabel(
                        fontSize: 10.5.sp.clamp(9.5, 12.5),
                        color: ink,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    if (!auth.isAuthenticated)
                      InkWell(
                        onTap: () => AuthSheet.show(context),
                        child: Text(
                          'Sign in to join the discussion',
                          style: AppTypography.deskLabel(
                            fontSize: 10.5.sp.clamp(10, 12.5),
                            color: ink,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      )
                    else
                      Text(
                        'Posting as ${auth.currentUser.displayName} • Subscriber Desk',
                        style: AppTypography.deskLabel(
                          fontSize: 10.5.sp.clamp(10, 12.5),
                          color: ink,
                        ),
                      ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commentController,
                            readOnly: !auth.isAuthenticated,
                            onTap: auth.isAuthenticated
                                ? null
                                : () => AuthSheet.show(context),
                            decoration: InputDecoration(
                              hintText: auth.isAuthenticated
                                  ? 'Add a dispatch remark...'
                                  : 'Sign in to join the discussion',
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: ink,
                            foregroundColor: isDark
                                ? AppColors.inkBlack
                                : AppColors.paperWhite,
                          ),
                          onPressed: () async {
                            if (!auth.isAuthenticated) {
                              await AuthSheet.show(context);
                              return;
                            }
                            final text = _commentController.text.trim();
                            if (text.isEmpty) return;
                            _commentController.clear();
                            final outcome = await reader.postComment(
                              text,
                              author: auth.commentAuthorLabel,
                              avatarUrl: auth.currentUser.avatarUrl ?? '',
                            );
                            if (!outcome.ok && outcome.message != null) {
                              // Give the reader their text back to edit.
                              _commentController.text = text;
                            }
                            if (context.mounted) {
                              await _handleOutcome(context, outcome);
                            }
                          },
                          child: Text(
                            auth.isAuthenticated ? 'POST' : 'SIGN IN',
                            style: AppTypography.deskLabel(
                              fontSize: 10.sp.clamp(9, 12),
                              color: isDark
                                  ? AppColors.inkBlack
                                  : AppColors.paperWhite,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    if (reader.comments.isEmpty)
                      Text(
                        'No reader remarks on this dispatch yet.',
                        style: AppTypography.editorialBody(
                          fontSize: 13.5.sp.clamp(12.5, 15.5),
                          color: subInk,
                        ),
                      )
                    else
                      ...reader.comments.map((comment) => Container(
                            margin: EdgeInsets.only(bottom: 8.h),
                            padding: EdgeInsets.all(10.w),
                            decoration: BoxDecoration(
                              color: AppColors.paperSecondary(isDark),
                              border:
                                  Border.all(color: AppColors.rule(isDark)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        comment.author,
                                        style: AppTypography.deskLabel(
                                          fontSize: 10.5.sp.clamp(9.5, 12.5),
                                          color: ink,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () async {
                                            if (!auth.isAuthenticated) {
                                              await AuthSheet.show(context);
                                              return;
                                            }
                                            final outcome = await reader
                                                .toggleCommentLike(comment.id);
                                            if (context.mounted) {
                                              await _handleOutcome(
                                                  context, outcome);
                                            }
                                          },
                                          child: Text(
                                            '♥ ${comment.likes}',
                                            style: AppTypography.deskLabel(
                                              fontSize: 10.sp.clamp(9, 12),
                                              color: subInk,
                                            ),
                                          ),
                                        ),
                                        if (comment.canDelete ||
                                            auth.isAuthenticated)
                                          _CommentMenu(
                                            canDelete: comment.canDelete,
                                            color: subInk,
                                            onSelected: (action) =>
                                                _onCommentAction(
                                              context,
                                              reader,
                                              comment.id,
                                              action,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  comment.text,
                                  style: AppTypography.editorialBody(
                                    fontSize: 13.5.sp.clamp(12.5, 15.5),
                                    color: ink,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          )),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small overflow menu on a comment: Delete for your own (or as moderator),
/// Report for other readers' comments.
class _CommentMenu extends StatelessWidget {
  final bool canDelete;
  final Color color;
  final ValueChanged<String> onSelected;

  const _CommentMenu({
    required this.canDelete,
    required this.color,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Comment options',
      padding: EdgeInsets.zero,
      iconSize: 18,
      icon: Icon(Icons.more_vert, size: 18, color: color),
      onSelected: onSelected,
      itemBuilder: (_) => canDelete
          ? const [
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ]
          : const [
              PopupMenuItem(value: 'report:spam', child: Text('Report as spam')),
              PopupMenuItem(
                  value: 'report:abuse', child: Text('Report as abusive')),
              PopupMenuItem(value: 'report:other', child: Text('Report (other)')),
            ],
    );
  }
}

class _ReaderActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDark;
  final VoidCallback onTap;

  const _ReaderActionPill({
    required this.icon,
    required this.label,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: ink),
            SizedBox(width: 5.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.deskLabel(
                  fontSize: 10.sp.clamp(9, 12),
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

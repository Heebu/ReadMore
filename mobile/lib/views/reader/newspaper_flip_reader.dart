import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/responsive_helper.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/reader_viewmodel.dart';
import 'newspaper_page_sheet.dart';

enum _FlipDirection { none, forward, backward }

/// Interactive 3D Newspaper Page-Flip & Open Two-Page Book Spread Reader.
///
/// - On phones (`< 720dp`): Presents single broadsheet sheets with interactive
///   3D `Matrix4` perspective page-turn gestures (`rotateY` + dynamic paper curl shadow).
/// - On tablets/foldables/desktop (`>= 720dp`): Presents a bound **Two-Page Open Book
///   Spread** with center spine crease, stacked paper edge depth, and 3D spine-pivoted
///   leaf-turning animation when flipping between articles.
class NewspaperFlipReader extends StatefulWidget {
  const NewspaperFlipReader({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const NewspaperFlipReader(),
      ),
    );
  }

  @override
  State<NewspaperFlipReader> createState() => _NewspaperFlipReaderState();
}

class _NewspaperFlipReaderState extends State<NewspaperFlipReader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  ReaderViewModel? _readerVm;
  _FlipDirection _direction = _FlipDirection.none;
  double _dragWidth = 360.0;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readerVm = context.read<ReaderViewModel>();
  }

  @override
  void dispose() {
    _readerVm?.stopNarration();
    _flipController.dispose();
    super.dispose();
  }

  bool _canStepForward(ReaderViewModel vm, bool isSpread) {
    final step = isSpread && vm.currentIndex + 2 < vm.deck.length ? 2 : 1;
    return vm.currentIndex + step < vm.deck.length;
  }

  bool _canStepBackward(ReaderViewModel vm) => vm.currentIndex > 0;

  void _onDragUpdate(
    DragUpdateDetails details,
    double width,
    ReaderViewModel vm,
    bool isSpread,
  ) {
    final dx = details.primaryDelta ?? 0.0;
    if (dx == 0 || width <= 0) return;
    _dragWidth = width;

    if (_direction == _FlipDirection.none) {
      if (dx < 0 && _canStepForward(vm, isSpread)) {
        setState(() => _direction = _FlipDirection.forward);
      } else if (dx > 0 && _canStepBackward(vm)) {
        setState(() => _direction = _FlipDirection.backward);
      } else {
        return;
      }
    }

    final deltaProgress = _direction == _FlipDirection.forward
        ? (-dx / width)
        : (dx / width);
    final nextVal = (_flipController.value + deltaProgress).clamp(0.0, 1.0);
    setState(() => _flipController.value = nextVal);
  }

  Future<void> _onDragEnd(
    DragEndDetails details,
    ReaderViewModel vm,
    bool isSpread,
  ) async {
    if (_direction == _FlipDirection.none) return;

    final velocity = details.primaryVelocity ?? 0.0;
    final flickCommit = (_direction == _FlipDirection.forward &&
            velocity < -320) ||
        (_direction == _FlipDirection.backward && velocity > 320);

    final shouldComplete = _flipController.value > 0.36 || flickCommit;

    if (shouldComplete) {
      await _flipController.forward();
      HapticFeedback.lightImpact();
      if (_direction == _FlipDirection.forward) {
        await vm.nextPage(spreadStep: isSpread);
      } else {
        await vm.prevPage(spreadStep: isSpread);
      }
    } else {
      await _flipController.reverse();
    }

    if (mounted) {
      setState(() {
        _flipController.value = 0.0;
        _direction = _FlipDirection.none;
      });
    }
  }

  Future<void> _animateTurn({
    required _FlipDirection dir,
    required ReaderViewModel vm,
    required bool isSpread,
  }) async {
    if (_flipController.isAnimating) return;
    if (dir == _FlipDirection.forward && !_canStepForward(vm, isSpread)) return;
    if (dir == _FlipDirection.backward && !_canStepBackward(vm)) return;

    setState(() => _direction = dir);
    await _flipController.forward();
    HapticFeedback.lightImpact();
    if (dir == _FlipDirection.forward) {
      await vm.nextPage(spreadStep: isSpread);
    } else {
      await vm.prevPage(spreadStep: isSpread);
    }
    if (mounted) {
      setState(() {
        _flipController.value = 0.0;
        _direction = _FlipDirection.none;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AuthViewModel>().isDarkMode;
    final reader = context.watch<ReaderViewModel>();
    final article = reader.activeArticle;
    final isSpread = ResponsiveHelper.isBookSpread(context);
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);

    if (article == null) {
      return Scaffold(
        backgroundColor: AppColors.paperBg(isDark),
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Return to Broadsheet'),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF07080A)
          : (isSpread ? const Color(0xFFDCD6C8) : AppColors.paperBg(false)),
      body: SafeArea(
        child: Column(
          children: [
            // Reader Folio Top Control Bar
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: AppColors.surfaceBg(isDark),
                border: Border(bottom: BorderSide(color: ink, width: 1.4)),
              ),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: ink),
                    tooltip: 'Close broadsheet',
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      isSpread
                          ? 'OPEN BOOK EDITION • PAGES ${reader.currentIndex + 1}–${math.min(reader.currentIndex + 2, reader.deck.length)} OF ${reader.deck.length}'
                          : 'NEWSPAPER SHEET ${reader.currentIndex + 1} OF ${reader.deck.length}',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12.5),
                        color: ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: reader.decreaseFontSize,
                    icon: Text(
                      'A-',
                      style: AppTypography.deskLabel(
                        fontSize: 11.5.sp.clamp(10.5, 13.5),
                        color: ink,
                      ),
                    ),
                    tooltip: 'Decrease text size',
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: reader.increaseFontSize,
                    icon: Text(
                      'A+',
                      style: AppTypography.deskLabel(
                        fontSize: 12.5.sp.clamp(11.5, 14.5),
                        color: ink,
                      ),
                    ),
                    tooltip: 'Increase text size',
                  ),
                ],
              ),
            ),

            // Interactive 3D Page-Flip / Open Two-Page Book Spread Viewport
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth > 0
                      ? constraints.maxWidth
                      : _dragWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragUpdate: (d) =>
                        _onDragUpdate(d, isSpread ? width / 2 : width, reader, isSpread),
                    onHorizontalDragEnd: (d) => _onDragEnd(d, reader, isSpread),
                    child: isSpread
                        ? _buildTabletBookSpread(reader, isDark)
                        : _buildMobileSingleSheetFlip(reader, isDark),
                  );
                },
              ),
            ),

            // Bottom Folio Navigation & Gesture Hint Bar
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: AppColors.ribbonBg(isDark),
                border: Border(top: BorderSide(color: AppColors.rule(isDark))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: _canStepBackward(reader)
                        ? () => _animateTurn(
                              dir: _FlipDirection.backward,
                              vm: reader,
                              isSpread: isSpread,
                            )
                        : null,
                    icon: Icon(
                      Icons.arrow_back,
                      size: 16,
                      color: _canStepBackward(reader)
                          ? ink
                          : AppColors.textMuted,
                    ),
                    label: Text(
                      'PREV SHEET',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: _canStepBackward(reader)
                            ? ink
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      '← SWIPE TO TURN PAGE →',
                      style: AppTypography.deskLabel(
                        fontSize: 8.5.sp.clamp(8, 10.5),
                        color: subInk,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _canStepForward(reader, isSpread)
                        ? () => _animateTurn(
                              dir: _FlipDirection.forward,
                              vm: reader,
                              isSpread: isSpread,
                            )
                        : null,
                    label: Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: _canStepForward(reader, isSpread)
                          ? ink
                          : AppColors.textMuted,
                    ),
                    icon: Text(
                      'NEXT SHEET',
                      style: AppTypography.deskLabel(
                        fontSize: 10.sp.clamp(9, 12),
                        color: _canStepForward(reader, isSpread)
                            ? ink
                            : AppColors.textMuted,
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

  /// Mobile single-sheet interactive 3D left-spine page-flip deck.
  Widget _buildMobileSingleSheetFlip(ReaderViewModel reader, bool isDark) {
    final current = reader.activeArticle!;
    final idx = reader.currentIndex;
    final total = reader.deck.length;
    final hasNext = idx + 1 < total;
    final hasPrev = idx - 1 >= 0;

    return Padding(
      padding: EdgeInsets.all(10.w),
      child: AnimatedBuilder(
        animation: _flipController,
        builder: (context, _) {
          final progress = _flipController.value;
          final creaseShadowAlpha =
              math.sin(progress * math.pi).clamp(0.0, 1.0) * 0.28;

          if (_direction == _FlipDirection.forward && hasNext) {
            final nextArticle = reader.deck[idx + 1];
            final angle = progress * math.pi;
            return Stack(
              fit: StackFit.expand,
              children: [
                NewspaperPageSheet(
                  key: ValueKey('sheet-under-${nextArticle.id}'),
                  article: nextArticle,
                  pageNumber: idx + 2,
                  totalPages: total,
                  isInteractivePrimary: false,
                ),
                if (creaseShadowAlpha > 0)
                  IgnorePointer(
                    child: Container(
                      color: Colors.black.withValues(alpha: creaseShadowAlpha),
                    ),
                  ),
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateY(-angle),
                  child: angle < math.pi / 2
                      ? NewspaperPageSheet(
                          key: ValueKey('sheet-front-${current.id}'),
                          article: current,
                          pageNumber: idx + 1,
                          totalPages: total,
                        )
                      : Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..rotateY(math.pi),
                          child: _PaperReverseSideSheet(isDark: isDark),
                        ),
                ),
              ],
            );
          }

          if (_direction == _FlipDirection.backward && hasPrev) {
            final prevArticle = reader.deck[idx - 1];
            final angle = (1.0 - progress) * math.pi;
            return Stack(
              fit: StackFit.expand,
              children: [
                NewspaperPageSheet(
                  key: ValueKey('sheet-base-${current.id}'),
                  article: current,
                  pageNumber: idx + 1,
                  totalPages: total,
                  isInteractivePrimary: false,
                ),
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateY(-angle),
                  child: angle < math.pi / 2
                      ? NewspaperPageSheet(
                          key: ValueKey('sheet-prev-${prevArticle.id}'),
                          article: prevArticle,
                          pageNumber: idx,
                          totalPages: total,
                        )
                      : Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..rotateY(math.pi),
                          child: _PaperReverseSideSheet(isDark: isDark),
                        ),
                ),
              ],
            );
          }

          return NewspaperPageSheet(
            key: ValueKey('sheet-active-${current.id}'),
            article: current,
            pageNumber: idx + 1,
            totalPages: total,
          );
        },
      ),
    );
  }

  /// Tablet/foldable open two-page broadsheet book spread with stacked paper rims
  /// and center-spine 3D page turn animation.
  Widget _buildTabletBookSpread(ReaderViewModel reader, bool isDark) {
    final leftArticle = reader.activeArticle!;
    final rightArticle = reader.companionArticle;
    final idx = reader.currentIndex;
    final total = reader.deck.length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Container(
          margin: EdgeInsets.symmetric(horizontal: 18.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: AppColors.paperSecondary(isDark),
            border: Border.all(
              color: isDark ? const Color(0xFF424450) : const Color(0xFFB5AE9C),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: AnimatedBuilder(
            animation: _flipController,
            builder: (context, _) {
              final progress = _flipController.value;
              final forward = _direction == _FlipDirection.forward;
              final backward = _direction == _FlipDirection.backward;

              final underRightArticle =
                  (forward && idx + 3 < total) ? reader.deck[idx + 3] : null;
              final backLeafArticle =
                  (forward && idx + 2 < total) ? reader.deck[idx + 2] : null;

              return Stack(
                fit: StackFit.expand,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // LEFT BOOK PAGE (Primary Story)
                      Expanded(
                        child: NewspaperPageSheet(
                          key: ValueKey('book-left-${leftArticle.id}'),
                          article: backward && idx - 2 >= 0
                              ? reader.deck[idx - 2]
                              : leftArticle,
                          pageNumber:
                              backward && idx - 2 >= 0 ? idx - 1 : idx + 1,
                          totalPages: total,
                        ),
                      ),

                      // Center Book Binding Spine Crease
                      Container(
                        width: 14,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Colors.black.withValues(alpha: 0.04),
                              Colors.black.withValues(alpha: 0.28),
                              Colors.black.withValues(alpha: 0.04),
                            ],
                          ),
                        ),
                      ),

                      // RIGHT BOOK PAGE (Companion Story or Interactive Flipping Leaf)
                      Expanded(
                        child: _buildBookRightHalf(
                          reader: reader,
                          isDark: isDark,
                          progress: progress,
                          forward: forward,
                          rightArticle: rightArticle,
                          underRightArticle: underRightArticle,
                          backLeafArticle: backLeafArticle,
                          idx: idx,
                          total: total,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBookRightHalf({
    required ReaderViewModel reader,
    required bool isDark,
    required double progress,
    required bool forward,
    required Article? rightArticle,
    required Article? underRightArticle,
    required Article? backLeafArticle,
    required int idx,
    required int total,
  }) {
    final frontLeaf = rightArticle != null
        ? NewspaperPageSheet(
            key: ValueKey('book-right-${rightArticle.id}'),
            article: rightArticle,
            pageNumber: idx + 2,
            totalPages: total,
            isInteractivePrimary: false,
            isRightPage: true,
          )
        : _EndOfEditionSpreadPage(isDark: isDark, totalPages: total);

    if (!forward) return frontLeaf;

    final angle = progress * math.pi;
    final underneath = underRightArticle != null
        ? NewspaperPageSheet(
            key: ValueKey('book-under-right-${underRightArticle.id}'),
            article: underRightArticle,
            pageNumber: idx + 4,
            totalPages: total,
            isInteractivePrimary: false,
            isRightPage: true,
          )
        : _EndOfEditionSpreadPage(isDark: isDark, totalPages: total);

    return Stack(
      fit: StackFit.expand,
      children: [
        underneath,
        Transform(
          alignment: Alignment.centerLeft,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(-angle),
          child: angle < math.pi / 2
              ? frontLeaf
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(math.pi),
                  child: backLeafArticle != null
                      ? NewspaperPageSheet(
                          key: ValueKey('book-back-${backLeafArticle.id}'),
                          article: backLeafArticle,
                          pageNumber: idx + 3,
                          totalPages: total,
                          isInteractivePrimary: false,
                        )
                      : _PaperReverseSideSheet(isDark: isDark),
                ),
        ),
      ],
    );
  }
}

class _PaperReverseSideSheet extends StatelessWidget {
  final bool isDark;

  const _PaperReverseSideSheet({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ribbonBg(isDark),
        border: Border.all(color: AppColors.rule(isDark)),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'R',
            style: AppTypography.blackletterSeal(fontSize: 42, color: ink),
          ),
          Text(
            'READMORE CHRONICLE',
            style: AppTypography.deskLabel(fontSize: 10, color: ink),
          ),
        ],
      ),
    );
  }
}

class _EndOfEditionSpreadPage extends StatelessWidget {
  final bool isDark;
  final int totalPages;

  const _EndOfEditionSpreadPage({
    required this.isDark,
    required this.totalPages,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.paper(isDark),
        border: Border.all(color: AppColors.rule(isDark)),
      ),
      padding: EdgeInsets.all(24.w),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'R',
            style: AppTypography.blackletterSeal(fontSize: 48, color: ink),
          ),
          SizedBox(height: 10.h),
          Text(
            'END OF TODAY\'S PRINT FOLIO',
            style: AppTypography.deskLabel(fontSize: 11, color: ink),
          ),
          SizedBox(height: 6.h),
          Text(
            'You have turned through all $totalPages sheets in this section. Flip left or return to the Front Page for another desk.',
            textAlign: TextAlign.center,
            style: AppTypography.editorialBody(fontSize: 14, color: subInk),
          ),
        ],
      ),
    );
  }
}

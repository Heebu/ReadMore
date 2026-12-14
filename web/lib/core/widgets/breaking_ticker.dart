import 'package:flartdart/flartdart.dart';
import 'package:news_models/news_models.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import 'centered_shell.dart';

/// Breaking-news strip: pulsing fire-red badge and a headline marquee that
/// loops endlessly (pauses on hover). FlartDart has no looping animation
/// widget, so the scroll uses the `rm-marquee` keyframes in index.html.
class BreakingTicker extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const BreakingTicker({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final items = <Article>[
      ...vm.breakingArticles,
      ...vm.headlinesArticles.where((a) => !vm.breakingArticles.contains(a)),
    ].take(8).toList();
    if (items.isEmpty) return const FDSizedBox(height: 0);
    final isBreaking = vm.breakingArticles.isNotEmpty;

    Widget headline(Article a) => FDGestureDetector(
          onTap: () => vm.openArticleReader(a),
          child: FDRow(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            cssStyle: const {'padding-right': '40px', 'cursor': 'pointer'},
            children: [
              FDText('●', style: TextStyle(fontSize: 8, color: p.accent)),
              const FDSizedBox(width: 12),
              FDText(
                a.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFamily: AppFonts.body,
                  color: FlartColor('#F5F5F5'),
                ),
              ),
            ],
          ),
        );

    return FDContainer(
      width: double.infinity,
      decoration: const BoxDecoration(color: FlartColor('#0B0B0B')),
      child: CenteredShell(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 28, vertical: 9),
        child: FDRow(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Reveal(
              offsetY: 0,
              offsetX: -16,
              child: FDContainer(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: FDRow(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: 7,
                  children: [
                    const LiveDot(palette: AppPalette.dark, size: 7),
                    FDText(
                      isBreaking ? 'BREAKING' : 'LATEST',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFamily: AppFonts.display,
                        letterSpacing: 0.1,
                        color: FlartColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const FDSizedBox(width: 16),
            Expanded(
              child: FDContainer(
                cssStyle: const {
                  'overflow': 'hidden',
                  'min-width': '0',
                  'mask-image': 'linear-gradient(90deg, transparent, #000 4%, #000 96%, transparent)',
                  '-webkit-mask-image': 'linear-gradient(90deg, transparent, #000 4%, #000 96%, transparent)',
                },
                child: FDElement(
                  tag: 'div',
                  attributes: const {'class': 'rm-marquee'},
                  // Two copies so the loop is seamless at -50%.
                  children: [for (final a in [...items, ...items]) headline(a)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

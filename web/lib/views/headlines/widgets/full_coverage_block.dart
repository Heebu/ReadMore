import 'package:flartdart/flartdart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/compact_article_tile.dart';
import '../../../viewmodels/news_app_viewmodel.dart';

/// Google News "Full Coverage" block displaying multiple editorial perspectives.
class FullCoverageBlock extends StatelessWidget {
  final NewsAppViewModel vm;

  const FullCoverageBlock({
    required this.vm,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).isSmall;
    final cluster = vm.fullCoverageCluster;
    if (cluster == null) {
      // No real story cluster available: hide the block rather than invent one.
      return const FDSizedBox(height: 0);
    }

    return FDContainer(
      id: 'full-coverage-block',
      decoration: BoxDecoration(
        color: AppPalette.of(vm.isDarkMode).surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppPalette.of(vm.isDarkMode).borderStrong,
          width: 1,
        ),
      ),
      padding: EdgeInsets.all(isMobile ? 16 : 20),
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
          FDWrap(
            alignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            cssStyle: const {'width': '100%', 'max-width': '100%'},
            children: [
              FDRow(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  FDContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppPalette.of(vm.isDarkMode).inverse,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: FDText(
                      '❖',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.of(vm.isDarkMode).onInverse,
                      ),
                    ),
                  ),
                  const FDSizedBox(width: 8),
                  FDText(
                    'Full coverage',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      fontFamily: AppFonts.display,
                      letterSpacing: 0.1,
                      color: AppPalette.of(vm.isDarkMode).text,
                    ),
                  ),
                ],
              ),
              FDGestureDetector(
                onTap: () => vm.openFullCoverage(),
                child: FDText(
                  cluster.alternativePerspectives.isNotEmpty
                      ? 'See all ${1 + cluster.alternativePerspectives.length} perspectives →'
                      : 'Full coverage →',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    fontFamily: AppFonts.display,
                    letterSpacing: 0.08,
                    color: AppPalette.of(vm.isDarkMode).textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const FDSizedBox(height: 12),
          FDText(
            cluster.topicHeadline,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              fontFamily: AppFonts.display,
              letterSpacing: -0.01,
              color: AppPalette.of(vm.isDarkMode).text,
            ),
          ),
          const FDSizedBox(height: 14),
          FDColumn(
            children: cluster.alternativePerspectives.map((persp) {
              return CompactArticleTile(
                article: persp,
                vm: vm,
                showThumbnail: false,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../headlines/widgets/articles_grid.dart';
import 'page_kit.dart';

/// For you: recommendations tuned to the reader's topics, with a topic strip
/// and a discovery-mix meter.
class ForYouView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const ForYouView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final articlesToShow = vm.personalizedArticles;
    final discovery = (vm.serendipityLevel * 100).clamp(0, 100).toInt();

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(
          palette: p,
          isMobile: isMobile,
          eyebrow: 'Personalised',
          title: 'For you',
          subtitle: 'Stories picked from the topics you follow and what you have been reading lately.',
          trailing: [
            FireButton(
              label: 'Edit topics',
              icon: 'tune',
              palette: p,
              onPressed: () => vm.openInterestsModal(),
            ),
          ],
        ),
        const FDSizedBox(height: 24),

        // Topics + discovery mix
        Reveal(
          index: 1,
          child: SectionCard(
            palette: p,
            padding: EdgeInsets.all(isMobile ? 18 : 24),
            child: FDColumn(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Eyebrow('Topics you follow', palette: p),
                    if (vm.userInterests.isEmpty)
                      FDText(
                        'You are not following any topics yet.',
                        style: TextStyle(fontSize: 13, fontFamily: AppFonts.body, color: p.textMuted),
                      )
                    else
                      FDWrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < vm.userInterests.length; i++)
                            Reveal(
                              index: i,
                              offsetY: 8,
                              child: SelectChip(
                                label: '#${vm.userInterests.elementAt(i)}',
                                selected: false,
                                dense: true,
                                palette: p,
                                onTap: () => vm.openInterestsModal(),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                Hairline(palette: p),
                _DiscoveryMeter(palette: p, percent: discovery),
              ],
            ),
          ),
        ),
        const FDSizedBox(height: 28),

        // Personalized feed or empty state
        if (articlesToShow.isEmpty)
          Reveal(
            index: 2,
            child: EmptyStateWidget(
              emoji: '✨',
              title: 'Nothing matches your topics yet',
              description: 'Follow a few more topics, or browse top stories while we find more for you.',
              actionLabel: 'Edit topics',
              onAction: () => vm.openInterestsModal(),
            ),
          )
        else
          Reveal(
            index: 2,
            child: ArticlesGrid(
              articles: articlesToShow,
              columns: isMobile ? 1 : (isTablet ? 2 : 3),
              vm: vm,
            ),
          ),
      ],
    );
  }
}

/// "Discovery mix" bar: how much of the feed comes from outside the reader's
/// usual topics.
class _DiscoveryMeter extends StatelessWidget {
  const _DiscoveryMeter({required this.palette, required this.percent});

  final AppPalette palette;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        FDRow(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            FDRow(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 8,
              children: [
                FDIcon(icon: 'explore', size: 16, color: p.accent),
                FDText(
                  'Discovery mix',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: p.text),
                ),
              ],
            ),
            FDText(
              '$percent%',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, color: p.accent),
            ),
          ],
        ),
        FDContainer(
          height: 6,
          decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(AppRadius.pill)),
          clipBehavior: Clip.antiAlias,
          cssStyle: const {'width': '100%'},
          // FDAnimatedContainer only takes pixel widths, so the fill uses a
          // percentage width with a CSS transition.
          child: Reveal(
            offsetY: 0,
            offsetX: -40,
            child: FDContainer(
              height: 6,
              decoration: BoxDecoration(gradient: p.fireGradient, borderRadius: BorderRadius.circular(AppRadius.pill)),
              cssStyle: {'width': '$percent%', 'transition': 'width 520ms cubic-bezier(0.4, 0, 0.2, 1)'},
            ),
          ),
        ),
        FDText(
          'Some stories come from outside your usual topics so your feed stays varied.',
          style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
        ),
      ],
    );
  }
}

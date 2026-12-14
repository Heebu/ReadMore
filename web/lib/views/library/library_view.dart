import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/empty_state_widget.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../for_you/page_kit.dart';
import '../headlines/widgets/articles_grid.dart';

/// Saved: bookmarks, the read-later queue (with total reading time) and
/// reading history.
class LibraryView extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const LibraryView({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final tabs = [
      ('bookmarks', 'Bookmarks', vm.bookmarkedIds.length, 'bookmark'),
      ('read_later', 'Read later', vm.readLaterIds.length, 'schedule'),
      ('history', 'History', vm.readingHistoryIds.length, 'history'),
    ];

    final displayed = vm.libraryArticles;

    final totalReadingMinutes = displayed.fold<int>(0, (sum, a) => sum + a.readTimeMinutes);

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageIntro(
          palette: p,
          isMobile: isMobile,
          eyebrow: 'Your library',
          title: 'Saved',
          subtitle: 'Bookmarks, your read-later queue and everything you have read recently.',
        ),
        const FDSizedBox(height: 20),

        // Tabs + clear history
        Reveal(
          index: 1,
          child: FDWrap(
            alignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            cssStyle: const {'width': '100%', 'max-width': '100%'},
            children: [
              FDContainer(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                cssStyle: const {'max-width': '100%', 'overflow-x': 'auto'},
                child: FDRow(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    for (final (id, name, count, icon) in tabs)
                      SelectChip(
                        label: name,
                        icon: icon,
                        badge: '$count',
                        dense: isMobile,
                        selected: vm.libraryTab == id,
                        palette: p,
                        onTap: () => vm.setLibraryTab(id),
                      ),
                  ],
                ),
              ),
              if (vm.libraryTab == 'history' && vm.readingHistoryIds.isNotEmpty)
                FireButton(
                  label: 'Clear history',
                  icon: 'delete_sweep',
                  variant: FireButtonVariant.ghost,
                  dense: true,
                  palette: p,
                  onPressed: () => vm.clearReadingHistory(),
                ),
            ],
          ),
        ),
        const FDSizedBox(height: 20),

        // Guest notice
        if (!vm.isAuthenticated) ...[
          Reveal(
            index: 2,
            child: NoticeBanner(
              palette: p,
              icon: 'cloud_sync',
              text: 'You are browsing as a guest. Sign in to keep your bookmarks, queue and history in sync across devices.',
              action: FireButton(
                label: 'Sign in',
                dense: true,
                palette: p,
                onPressed: () => vm.openAuthModal(tab: 'signin'),
              ),
            ),
          ),
          const FDSizedBox(height: 16),
        ],

        // Read-later total time
        if (vm.libraryTab == 'read_later' && displayed.isNotEmpty) ...[
          Reveal(
            index: 2,
            child: NoticeBanner(
              palette: p,
              icon: 'timer',
              accent: true,
              text: 'About $totalReadingMinutes ${totalReadingMinutes == 1 ? 'minute' : 'minutes'} of reading across '
                  '${displayed.length} ${displayed.length == 1 ? 'article' : 'articles'}.',
            ),
          ),
          const FDSizedBox(height: 16),
        ],
        const FDSizedBox(height: 4),

        // Saved items or empty state
        if (displayed.isEmpty)
          Reveal(
            index: 3,
            child: EmptyStateWidget(
              emoji: '📭',
              title: vm.libraryTab == 'bookmarks'
                  ? 'No bookmarks yet'
                  : (vm.libraryTab == 'read_later' ? 'Your read-later queue is empty' : 'No reading history yet'),
              description: 'Save stories while you browse and they will be waiting for you here.',
              actionLabel: 'Browse top stories',
              onAction: () => vm.setActiveScreen('headlines'),
            ),
          )
        else
          Reveal(
            index: 3,
            child: ArticlesGrid(articles: displayed, columns: isMobile ? 1 : 2, vm: vm),
          ),
      ],
    );
  }
}

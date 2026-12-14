import 'package:flartdart/flartdart.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import 'centered_shell.dart';

/// Primary section tabs. The active tab is fire red with an underline that
/// grows in (FDAnimatedContainer); others get a soft hover wash.
class PrimaryNavRibbon extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const PrimaryNavRibbon({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final saved = vm.bookmarkedIds.length + vm.readLaterIds.length;
    final navItems = [
      ('headlines', 'Top stories', 'bolt', 0),
      ('for_you', 'For you', 'auto_awesome', 0),
      ('local', 'Local', 'location_on', 0),
      ('markets', 'Markets', 'show_chart', 0),
      ('library', 'Saved', 'bookmark', saved),
      ('explore', 'Explore', 'explore', 0),
      ('profile', 'Account', 'person', 0),
    ];

    return FDContainer(
      id: 'rm-nav',
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.rule, width: 1)),
      ),
      child: CenteredShell(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 24),
        child: FDSingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: FDRow(
            mainAxisSize: MainAxisSize.min,
            cssStyle: const {'margin': '0 auto'},
            children: [
              for (final (i, (id, name, icon, badge)) in navItems.indexed) ...[
                if (i > 0) FDContainer(width: 1, height: 16, color: p.border),
                _NavTab(
                  label: name,
                  icon: icon,
                  badge: badge,
                  selected: vm.activeScreen == id,
                  palette: p,
                  onTap: () => vm.setActiveScreen(id),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.label,
    required this.icon,
    required this.badge,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final String icon;
  final int badge;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final color = selected ? p.accent : p.textMuted;
    return FDInkWell(
      onTap: onTap,
      hoverColor: p.surfaceAlt,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FDContainer(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 9),
            child: FDRow(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 7,
              cssStyle: const {'white-space': 'nowrap'},
              children: [
                FDText(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppFonts.display,
                    letterSpacing: 0.12,
                    color: selected ? color : p.text,
                  ),
                ),
                if (badge > 0)
                  FDContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: selected ? p.accent : p.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: FDText(
                      '$badge',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFamily: AppFonts.display,
                        color: selected ? p.onAccent : p.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          FDAnimatedContainer(
            duration: AppMotion.medium,
            curve: Curves.fastOutSlowIn,
            height: 3,
            width: selected ? 36 : 0,
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ],
      ),
    );
  }
}

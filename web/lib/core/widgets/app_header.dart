import 'package:flartdart/flartdart.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import 'app_text_field.dart';
import 'centered_shell.dart';

/// Newspaper masthead with search and account controls above it.
class AppHeader extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;
  final bool isTablet;

  const AppHeader({
    required this.vm,
    required this.isMobile,
    required this.isTablet,
    super.key,
  });

  AppPalette get p => AppPalette.of(vm.isDarkMode);

  @override
  Widget build(BuildContext context) {
    return FDContainer(
      id: 'rm-header',
      width: double.infinity,
      decoration: BoxDecoration(color: p.bg),
      child: CenteredShell(
        padding: EdgeInsets.fromLTRB(isMobile ? 14 : 28, isMobile ? 10 : 14, isMobile ? 14 : 28, 0),
        child: FDColumn(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          cssStyle: const {'width': '100%', 'min-width': '0'},
          children: [
            // Utility row: search on the left, controls on the right.
            isMobile
                ? FDRow(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [_controls()],
                  )
                : FDRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      FDContainer(width: isTablet ? 260 : 340, child: _search()),
                      _controls(),
                    ],
                  ),
            _masthead(),
            if (isMobile) ...[_search(), const FDSizedBox(height: 10)],
          ],
        ),
      ),
    );
  }

  Widget _search() {
    return FDContainer(
      id: 'header-search-container',
      width: double.infinity,
      cssStyle: const {'width': '100%', 'max-width': '100%', 'min-width': '0'},
      child: AppTextField(
        key: const ValueKey('header-search-input'),
        value: vm.searchQuery,
        placeholder: isTablet ? 'Search news…' : 'Search stories, topics and sources…',
        ariaLabel: 'Search stories, topics and sources',
        backgroundColor: p.surfaceAlt,
        borderColor: p.surfaceAlt,
        borderRadius: AppRadius.sm,
        style: TextStyle(fontSize: 15, fontFamily: AppFonts.body, color: p.text),
        prefixIcon: FDIcon(icon: FDIcons.search, size: 18, color: p.textMuted),
        onChanged: (val) => vm.setSearchQuery(val),
        onSubmitted: (val) => vm.setSearchQuery(val),
      ),
    );
  }

  /// Newspaper masthead: centred serif title between two "ears", over a
  /// thick-and-thin double rule.
  Widget _masthead() {
    final now = DateTime.now();
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final ear = TextStyle(fontSize: 12, fontStyle: FontStyle.italic, fontFamily: AppFonts.body, color: p.textMuted, height: 1.4);
    final earBold = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, letterSpacing: 0.12, color: p.text);

    Widget earBox(List<Widget> lines, CrossAxisAlignment align) => FDContainer(
          width: 170,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(border: Border.all(color: p.border, width: 1)),
          child: FDColumn(crossAxisAlignment: align, spacing: 2, children: lines),
        );

    final title = FDGestureDetector(
      onTap: () => vm.setActiveScreen('headlines'),
      child: Reveal(
        offsetY: -10,
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          cssStyle: const {'cursor': 'pointer', 'white-space': 'nowrap'},
          children: [
            FDText(
              'ReadMore',
              style: TextStyle(
                fontSize: isMobile ? 42 : (isTablet ? 60 : 76),
                fontWeight: FontWeight.w700,
                fontFamily: AppFonts.display,
                letterSpacing: -0.02,
                height: 1.0,
                color: p.text,
              ),
            ),
            FDText(
              '.',
              style: TextStyle(fontSize: isMobile ? 46 : (isTablet ? 64 : 82), fontWeight: FontWeight.w700, fontFamily: AppFonts.display, height: 1.0, color: p.accent),
            ),
          ],
        ),
      ),
    );

    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FDContainer(
          padding: EdgeInsets.symmetric(vertical: isMobile ? 6 : 12),
          child: isMobile
              ? FDColumn(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    title,
                    FDText('News that keeps up', style: ear),
                  ],
                )
              : FDRow(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (!isTablet)
                      earBox([
                        FDText('INDEPENDENT', style: earBold),
                        FDText('News that keeps up, from trusted publishers.', style: ear),
                      ], CrossAxisAlignment.start)
                    else
                      const FDSizedBox(width: 1),
                    title,
                    if (!isTablet)
                      earBox([
                        FDText('${vm.selectedEdition.toUpperCase()} EDITION', style: earBold),
                        FDText('${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}', style: ear),
                      ], CrossAxisAlignment.end)
                    else
                      const FDSizedBox(width: 1),
                  ],
                ),
        ),
        // Double rule under the masthead.
        FDContainer(height: 3, color: p.rule),
        const FDSizedBox(height: 2),
        FDContainer(height: 1, color: p.rule),
      ],
    );
  }

  Widget _controls() {
    final compact = isMobile || isTablet;
    return FDRow(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: isMobile ? 6 : 10,
      children: [
        _IconCircle(
          icon: FDIcons.notifications,
          palette: p,
          label: 'Notifications',
          badge: vm.hasUnreadNotifications,
          onTap: () => vm.toggleNotificationsModal(),
        ),
        if (!isMobile)
          _IconCircle(
            icon: 'tune',
            palette: p,
            label: 'Choose topics',
            onTap: () => vm.openInterestsModal(),
          ),
        ThemeSwitch(isDark: vm.isDarkMode, onToggle: vm.toggleDarkMode),
        if (vm.isAuthenticated && !isMobile)
          FDContainer(
            id: 'reading-streak-badge',
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: FDRow(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                FDIcon(icon: 'local_fire_department', size: 15, color: p.accent),
                FDText(
                  compact ? '${vm.currentUser.readingStreakDays}d' : '${vm.currentUser.readingStreakDays}-day streak',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: p.accent),
                ),
              ],
            ),
          ),
        if (!vm.currentUser.isPro && !isMobile)
          FireButton(
            label: 'Go Pro',
            icon: 'bolt',
            palette: p,
            variant: FireButtonVariant.soft,
            dense: true,
            onPressed: vm.openSubscriptionModal,
          ),
        if (vm.isAuthenticated)
          FDInkWell(
            onTap: () => vm.setActiveScreen('profile'),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            hoverColor: p.surfaceAlt,
            child: FDContainer(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: vm.currentUser.isPro ? p.accent : p.border, width: 2),
              ),
              child: FDContainer(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: p.inverse, shape: BoxShape.circle),
                child: FDCenter(
                  child: FDText(
                    vm.currentUser.displayName.isNotEmpty ? vm.currentUser.displayName[0].toUpperCase() : 'U',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      color: p.onInverse,
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          FireButton(
            label: 'Sign in',
            palette: p,
            dense: true,
            onPressed: () => vm.openAuthModal(),
          ),
      ],
    );
  }
}

/// Round icon button with hover wash and optional red badge.
class _IconCircle extends StatelessWidget {
  const _IconCircle({
    required this.icon,
    required this.palette,
    required this.label,
    required this.onTap,
    this.badge = false,
  });

  final String icon;
  final AppPalette palette;
  final String label;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    return FDTooltip(
      message: label,
      child: FDInkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        hoverColor: palette.accentSoft,
        child: FDContainer(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: palette.border, width: 1),
          ),
          // expand: the stack fills the 38px circle so the icon centres.
          child: FDStack(
            fit: StackFit.expand,
            children: [
              FDCenter(child: FDIcon(icon: icon, size: 19, color: palette.text)),
              if (badge)
                FDPositioned(
                  top: 7,
                  right: 8,
                  child: LiveDot(palette: palette, size: 8),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Animated light/dark switch: the knob slides across with
/// [FDAnimatedContainer] and the icon swaps with [AnimatedRotation].
class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({required this.isDark, required this.onToggle, super.key});

  final bool isDark;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDark);
    return FDTooltip(
      message: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      child: FDGestureDetector(
        onTap: onToggle,
        child: FDAnimatedContainer(
          duration: AppMotion.medium,
          curve: Curves.fastOutSlowIn,
          width: 62,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isDark ? p.surfaceAlt : p.inverse,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: p.borderStrong, width: 1),
          ),
          child: FDAnimatedContainer(
            duration: AppMotion.medium,
            curve: Curves.bounceOut,
            width: 24,
            height: 24,
            margin: EdgeInsets.only(left: isDark ? 30 : 0),
            decoration: BoxDecoration(
              color: isDark ? p.accent : FlartColors.white,
              shape: BoxShape.circle,
              boxShadow: const [BoxShadow(color: FlartColor('rgba(0,0,0,0.3)'), blurRadius: 6, offset: Offset(0, 2))],
            ),
            // line-height 0 stops the rotation wrapper adding a text line
            // box under the icon, which pushed it off-centre.
            child: FDContainer(
              width: 24,
              height: 24,
              cssStyle: const {'display': 'flex', 'align-items': 'center', 'justify-content': 'center', 'line-height': '0'},
              child: AnimatedRotation(
                turns: isDark ? 0.5 : 0,
                duration: AppMotion.slow,
                curve: Curves.fastOutSlowIn,
                child: FDIcon(
                  icon: isDark ? 'dark_mode' : 'light_mode',
                  size: 15,
                  color: isDark ? FlartColors.white : const FlartColor('#E8231A'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

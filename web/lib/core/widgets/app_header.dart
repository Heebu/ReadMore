import 'package:flartdart/flartdart.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../theme/app_theme.dart';
import '../theme/motion_widgets.dart';
import 'app_text_field.dart';
import 'centered_shell.dart';

/// Sticky, frosted header: logo, search, notifications, topics, theme switch,
/// Pro and account controls.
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
      decoration: BoxDecoration(
        color: vm.isDarkMode ? const FlartColor('rgba(8, 8, 8, 0.82)') : const FlartColor('rgba(255, 255, 255, 0.85)'),
        border: Border(bottom: BorderSide(color: p.border, width: 1)),
      ),
      child: CenteredShell(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 28, vertical: isMobile ? 10 : 14),
        child: isMobile
            ? FDColumn(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                cssStyle: const {'width': '100%', 'min-width': '0', 'max-width': '100%'},
                children: [
                  FDRow(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [_brand(), _controls()],
                  ),
                  _search(),
                ],
              )
            : FDRow(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _brand(),
                  Expanded(
                    child: FDContainer(
                      margin: EdgeInsets.symmetric(horizontal: isTablet ? 16 : 40),
                      cssStyle: const {'max-width': '560px', 'margin-left': 'auto', 'margin-right': 'auto'},
                      child: _search(),
                    ),
                  ),
                  _controls(),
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
        borderRadius: AppRadius.pill,
        style: TextStyle(fontSize: 14, fontFamily: AppFonts.body, color: p.text),
        prefixIcon: FDIcon(icon: FDIcons.search, size: 18, color: p.textMuted),
        onChanged: (val) => vm.setSearchQuery(val),
        onSubmitted: (val) => vm.setSearchQuery(val),
      ),
    );
  }

  Widget _brand() {
    return FDGestureDetector(
      onTap: () => vm.setActiveScreen('headlines'),
      child: FDContainer(
        cssStyle: const {'flex-shrink': '0', 'cursor': 'pointer'},
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Reveal(
              scale: 0.6,
              offsetY: 0,
              child: FDContainer(
                width: isMobile ? 34 : 40,
                height: isMobile ? 34 : 40,
                decoration: BoxDecoration(
                  gradient: p.fireGradient,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: p.accentGlow,
                ),
                child: FDCenter(
                  child: FDText(
                    'R',
                    style: TextStyle(
                      fontSize: isMobile ? 18 : 21,
                      fontWeight: FontWeight.w800,
                      fontFamily: AppFonts.display,
                      color: FlartColors.white,
                    ),
                  ),
                ),
              ),
            ),
            FDSizedBox(width: isMobile ? 9 : 11),
            FDColumn(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FDRow(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    FDText(
                      'ReadMore',
                      style: TextStyle(
                        fontSize: isMobile ? 19 : 23,
                        fontWeight: FontWeight.w700,
                        fontFamily: AppFonts.display,
                        letterSpacing: -0.03,
                        color: p.text,
                      ),
                    ),
                    FDText(
                      '.',
                      style: TextStyle(
                        fontSize: isMobile ? 22 : 26,
                        fontWeight: FontWeight.w800,
                        fontFamily: AppFonts.display,
                        color: p.accent,
                      ),
                    ),
                  ],
                ),
                if (!isMobile)
                  FDText(
                    'News that keeps up',
                    style: TextStyle(fontSize: 11, fontFamily: AppFonts.body, color: p.textMuted),
                  ),
              ],
            ),
          ],
        ),
      ),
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
          child: FDStack(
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
            child: FDCenter(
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

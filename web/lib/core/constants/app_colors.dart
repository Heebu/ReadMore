import 'package:flartdart/flartdart.dart';

import '../theme/app_theme.dart';

/// Legacy colour names, now mapped onto the modern black / white / fire-red
/// palette in [AppPalette]. New code should use `AppPalette.of(isDark)`.
class AppColors {
  static const _l = AppPalette.light;
  static const _d = AppPalette.dark;

  // Light mode surfaces
  static const lightBg = FlartColor('#F6F6F6');
  static const lightSurface = FlartColor('#FFFFFF');
  static const lightCard = FlartColor('#FFFFFF');
  static const lightCardSecondary = FlartColor('#EFEFEF');
  static const lightRibbon = FlartColor('#FFFFFF');
  static const lightNav = FlartColor('#FFFFFF');
  static const lightBreaking = FlartColor('#0B0B0B');
  static const lightInput = FlartColor('#EFEFEF');

  // Dark mode surfaces
  static const darkBg = FlartColor('#080808');
  static const darkSurface = FlartColor('#121212');
  static const darkCard = FlartColor('#121212');
  static const darkCardSecondary = FlartColor('#1B1B1B');
  static const darkRibbon = FlartColor('#0E0E0E');
  static const darkNav = FlartColor('#0E0E0E');
  static const darkBreaking = FlartColor('#121212');
  static const darkInput = FlartColor('#1B1B1B');

  // Ink (text) shades
  static const inkBlack = FlartColor('#0B0B0B');
  static const inkDark = FlartColor('#1A1A1A');
  static const inkMedium = FlartColor('#3D3D3D');
  static const inkLight = FlartColor('#666666');
  static const inkFaint = FlartColor('#9A9A9A');

  // Paper (surface) shades
  static const paperWhite = FlartColor('#FFFFFF');
  static const paperIvory = FlartColor('#F6F6F6');
  static const paperCream = FlartColor('#EFEFEF');
  static const paperMuted = FlartColor('#E4E4E4');
  static const paperDark = FlartColor('#1B1B1B');

  // Primary accent: fire red (names kept for compatibility)
  static const primaryBlue = FlartColor('#E8231A');
  static const primaryBlueHover = FlartColor('#C9170F');
  static const primaryBlueDark = FlartColor('#A8110A');
  static const primaryBlueLight = FlartColor('#FF5A4E');
  static const primaryBlueSubtle = FlartColor('rgba(232, 35, 26, 0.10)');

  static const fireRed = FlartColor('#E8231A');
  static const accentPurple = FlartColor('#1A1A1A');
  static const accentEmerald = FlartColor('#1A9E55');
  static const accentRed = FlartColor('#E8231A');
  static const accentAmber = FlartColor('#E8231A');

  // Markets
  static const bullGreen = FlartColor('#1A9E55');
  static const bullGreenSubtle = FlartColor('rgba(26, 158, 85, 0.12)');
  static const bearRed = FlartColor('#E8231A');
  static const bearRedSubtle = FlartColor('rgba(232, 35, 26, 0.10)');

  // Borders
  static const borderSubtle = FlartColor('rgba(128, 128, 128, 0.18)');
  static const borderRegular = FlartColor('rgba(128, 128, 128, 0.28)');
  static const borderHighlighted = FlartColor('#E8231A');
  static const borderDouble = FlartColor('#0B0B0B');

  // Text
  static const textPrimaryDark = FlartColor('#F5F5F5');
  static const textPrimaryLight = FlartColor('#0B0B0B');
  static const textSecondary = FlartColor('#7A7A7A');
  static const textMuted = FlartColor('#8A8A8A');
  static const textSubtle = FlartColor('#A8A8A8');

  static const modalBackdrop = FlartColor('rgba(0, 0, 0, 0.66)');

  static FlartColor ink(bool isDark) => isDark ? _d.text : _l.text;
  static FlartColor inkSecondary(bool isDark) => isDark ? _d.textMuted : _l.textMuted;
  static FlartColor paper(bool isDark) => isDark ? _d.surface : _l.surface;
  static FlartColor paperBg(bool isDark) => isDark ? _d.bg : _l.bg;
  static FlartColor cardBorder(bool isDark) => isDark ? _d.border : _l.border;
  static FlartColor accent(bool isDark) => isDark ? _d.accent : _l.accent;
}

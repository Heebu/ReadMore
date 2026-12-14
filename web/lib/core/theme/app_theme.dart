import 'package:flartdart/flartdart.dart';

/// ReadMore design system: black and white shades with fire red as the one
/// accent. Every screen reads its colours from [AppPalette.of] so light and
/// dark mode stay in step.
class AppPalette {
  const AppPalette._({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.elevated,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.textSubtle,
    required this.accent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentSoft,
    required this.accentBorder,
    required this.onAccent,
    required this.inverse,
    required this.onInverse,
    required this.positive,
    required this.negative,
    required this.overlay,
    required this.shadow,
  });

  final bool isDark;

  /// Page background.
  final FlartColor bg;

  /// Cards and panels.
  final FlartColor surface;

  /// Inputs, chips, hover fills.
  final FlartColor surfaceAlt;

  /// Menus, modals, popovers.
  final FlartColor elevated;
  final FlartColor border;
  final FlartColor borderStrong;

  final FlartColor text;
  final FlartColor textSecondary;
  final FlartColor textMuted;
  final FlartColor textSubtle;

  /// Fire red: primary buttons, active states, live markers, links on hover.
  final FlartColor accent;
  final FlartColor accentHover;
  final FlartColor accentPressed;
  final FlartColor accentSoft;
  final FlartColor accentBorder;
  final FlartColor onAccent;

  /// Solid black in light mode, white in dark mode (secondary buttons, badges).
  final FlartColor inverse;
  final FlartColor onInverse;

  /// Market up / down. Down uses the accent; up stays neutral-green so a red
  /// accent never reads as "price rising".
  final FlartColor positive;
  final FlartColor negative;

  /// Modal backdrop.
  final FlartColor overlay;
  final FlartColor shadow;

  static const light = AppPalette._(
    isDark: false,
    bg: FlartColor('#FFFFFF'),
    surface: FlartColor('#FFFFFF'),
    surfaceAlt: FlartColor('#F3F3F1'),
    elevated: FlartColor('#FFFFFF'),
    border: FlartColor('#DCDCDC'),
    borderStrong: FlartColor('#CACACA'),
    text: FlartColor('#0B0B0B'),
    textSecondary: FlartColor('#2E2E2E'),
    textMuted: FlartColor('#666666'),
    textSubtle: FlartColor('#9A9A9A'),
    accent: FlartColor('#E8231A'),
    accentHover: FlartColor('#C9170F'),
    accentPressed: FlartColor('#A8110A'),
    accentSoft: FlartColor('rgba(232, 35, 26, 0.09)'),
    accentBorder: FlartColor('rgba(232, 35, 26, 0.35)'),
    onAccent: FlartColor('#FFFFFF'),
    inverse: FlartColor('#0B0B0B'),
    onInverse: FlartColor('#FFFFFF'),
    positive: FlartColor('#1A9E55'),
    negative: FlartColor('#E8231A'),
    overlay: FlartColor('rgba(10, 10, 10, 0.55)'),
    shadow: FlartColor('rgba(0, 0, 0, 0.08)'),
  );

  static const dark = AppPalette._(
    isDark: true,
    bg: FlartColor('#0A0A0A'),
    surface: FlartColor('#0F0F0F'),
    surfaceAlt: FlartColor('#1B1B1B'),
    elevated: FlartColor('#181818'),
    border: FlartColor('#2A2A2A'),
    borderStrong: FlartColor('#3A3A3A'),
    text: FlartColor('#F5F5F5'),
    textSecondary: FlartColor('#D2D2D2'),
    textMuted: FlartColor('#9B9B9B'),
    textSubtle: FlartColor('#626262'),
    accent: FlartColor('#FF3326'),
    accentHover: FlartColor('#FF5A4E'),
    accentPressed: FlartColor('#E0241A'),
    accentSoft: FlartColor('rgba(255, 51, 38, 0.14)'),
    accentBorder: FlartColor('rgba(255, 51, 38, 0.45)'),
    onAccent: FlartColor('#FFFFFF'),
    inverse: FlartColor('#F5F5F5'),
    onInverse: FlartColor('#0B0B0B'),
    positive: FlartColor('#3DD68C'),
    negative: FlartColor('#FF3326'),
    overlay: FlartColor('rgba(0, 0, 0, 0.72)'),
    shadow: FlartColor('rgba(0, 0, 0, 0.5)'),
  );

  static AppPalette of(bool isDark) => isDark ? dark : light;

  /// Fire gradient for hero accents and the logo mark.
  Gradient get fireGradient => const Gradient(
        colors: [FlartColor('#FF6A1F'), FlartColor('#E8231A'), FlartColor('#A8110A')],
        direction: '135deg',
      );

  /// Newspaper pages are flat: cards are separated by rules, not shadows.
  List<BoxShadow> get cardShadow => const [];

  /// Column and section rules (ink colour).
  FlartColor get rule => text;

  List<BoxShadow> get liftShadow => [
        BoxShadow(
          color: isDark ? const FlartColor('rgba(0,0,0,0.65)') : const FlartColor('rgba(0,0,0,0.14)'),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ];

  List<BoxShadow> get accentGlow => [
        BoxShadow(color: accentBorder, blurRadius: 22, offset: const Offset(0, 8)),
      ];
}

/// Typefaces: Times New Roman throughout, like a printed newspaper.
/// Tinos (metric-compatible, loaded in web/index.html) covers Android and
/// Linux, which don't ship Times New Roman.
class AppFonts {
  static const _times = "'Times New Roman', Tinos, Times, serif";

  /// Masthead, headlines, labels, numbers.
  static const display = _times;

  /// Body copy and UI text.
  static const body = _times;
}

/// Motion tokens. Respect for `prefers-reduced-motion` lives in index.html.
class AppMotion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 520);
  static const entrance = Duration(milliseconds: 620);

  /// Delay between items in a staggered list.
  static const stagger = Duration(milliseconds: 55);

  static const ease = Curves.easeOut;
  static const emphasized = Curves.easeInOut;

  /// Stagger delay for the [index]th item, capped so long lists don't lag.
  static Duration staggerFor(int index, {int max = 10}) =>
      Duration(milliseconds: stagger.inMilliseconds * (index < max ? index : max));
}

class AppRadius {
  // Near-square corners for a printed look.
  static const sm = 2.0;
  static const md = 3.0;
  static const lg = 4.0;
  static const pill = 999.0;
}

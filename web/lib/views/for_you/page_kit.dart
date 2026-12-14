import 'package:flartdart/flartdart.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';

/// Shared building blocks for the For you, Local, Markets, Saved, Explore and
/// Account pages: page intro, animated chips, toggles, section cards and stat
/// tiles. Everything reads its colours from [AppPalette].

/// Large page header: eyebrow, Space Grotesk title with a fire-red full stop,
/// subtitle and optional trailing actions. Slides and fades in on mount.
class PageIntro extends StatelessWidget {
  const PageIntro({
    required this.palette,
    required this.title,
    required this.isMobile,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.trailing = const [],
    super.key,
  });

  final AppPalette palette;
  final String title;
  final bool isMobile;
  final String? eyebrow;
  final String? subtitle;

  /// Shown before the eyebrow text (for example a [LiveDot]).
  final Widget? leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final size = isMobile ? 34.0 : 46.0;

    final heading = FDContainer(
      cssStyle: const {'min-width': '0', 'max-width': '100%', 'flex': '1 1 320px'},
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (eyebrow != null)
            FDRow(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 8,
              children: [
                if (leading != null) leading!,
                Eyebrow(eyebrow!, palette: p, accent: true),
              ],
            ),
          FDText.rich(
            TextSpan(
              children: [
                TextSpan(text: title),
                TextSpan(text: '.', style: TextStyle(color: p.accent)),
              ],
            ),
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w700,
              fontFamily: AppFonts.display,
              letterSpacing: -size * 0.03,
              height: 1.05,
              color: p.text,
            ),
          ),
          if (subtitle != null)
            FDContainer(
              constraints: const BoxConstraints(maxWidth: 620),
              child: FDText(
                subtitle!,
                style: TextStyle(
                  fontSize: isMobile ? 14 : 15,
                  fontFamily: AppFonts.body,
                  height: 1.55,
                  color: p.textMuted,
                ),
              ),
            ),
        ],
      ),
    );

    return Reveal(
      offsetY: 16,
      child: FDContainer(
        cssStyle: const {'width': '100%'},
        child: FDWrap(
          alignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 16,
          cssStyle: const {'width': '100%', 'max-width': '100%'},
          children: [
            heading,
            if (trailing.isNotEmpty)
              FDWrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: trailing,
              ),
          ],
        ),
      ),
    );
  }
}

/// Pill chip whose selection animates (fill, border and padding) with
/// [FDAnimatedContainer]. Selected chips are fire red.
class SelectChip extends StatefulWidget {
  const SelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.palette,
    this.icon,
    this.badge,
    this.dense = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppPalette palette;

  /// Material icon name.
  final String? icon;
  final String? badge;
  final bool dense;

  @override
  State<SelectChip> createState() => _SelectChipState();
}

class _SelectChipState extends State<SelectChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final selected = widget.selected;
    final fg = selected ? p.onAccent : (_hover ? p.text : p.textSecondary);
    final fontSize = widget.dense ? 12.0 : 13.0;
    final hasBadge = widget.badge != null && widget.badge != '0';

    return FDInkWell(
      onTap: widget.onTap,
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      hoverColor: FlartColors.transparent,
      splashColor: FlartColors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: FDAnimatedContainer(
        duration: AppMotion.medium,
        curve: Curves.fastOutSlowIn,
        padding: EdgeInsets.symmetric(
          horizontal: widget.dense ? 12 : (selected ? 18 : 15),
          vertical: widget.dense ? 6 : 9,
        ),
        decoration: BoxDecoration(
          color: selected ? p.accent : (_hover ? p.surfaceAlt : p.surface),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? p.accent : (_hover ? p.borderStrong : p.border),
            width: 1,
          ),
          boxShadow: selected ? p.accentGlow : const [],
        ),
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 6,
          children: [
            if (widget.icon != null) FDIcon(icon: widget.icon, size: fontSize + 3, color: selected ? p.onAccent : p.textMuted),
            FDText(
              widget.label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFamily: AppFonts.body,
                color: fg,
              ),
            ),
            if (hasBadge)
              FDContainer(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? const FlartColor('rgba(255,255,255,0.22)') : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: FDText(
                  widget.badge!,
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
    );
  }
}

/// Horizontally scrolling row of chips (city / sector switchers).
class ChipScroller extends StatelessWidget {
  const ChipScroller({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return FDSingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: FDContainer(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 8,
          children: [
            for (var i = 0; i < children.length; i++) Reveal(index: i, offsetY: 0, offsetX: 12, child: children[i]),
          ],
        ),
      ),
    );
  }
}

/// Fire-red switch. The knob slides by animating the track's padding with
/// [FDAnimatedContainer]. Rendered inside a native `<button role="switch">`
/// (via [FDElement]) because FlartDart has no ARIA parameters on its
/// gesture widgets.
class FireToggle extends StatelessWidget {
  const FireToggle({
    required this.value,
    required this.onChanged,
    required this.palette,
    required this.label,
    super.key,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final AppPalette palette;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDElement(
      tag: 'button',
      attributes: {
        'type': 'button',
        'role': 'switch',
        'aria-checked': '$value',
        'aria-label': label,
      },
      styles: const {
        'background': 'none',
        'border': 'none',
        'padding': '0',
        'margin': '0',
        'cursor': 'pointer',
        'flex': 'none',
        'border-radius': '999px',
      },
      events: {'click': (_) => onChanged(!value)},
      children: [
        FDAnimatedContainer(
          duration: AppMotion.medium,
          curve: Curves.fastOutSlowIn,
          width: 46,
          height: 26,
          padding: EdgeInsets.only(left: value ? 23 : 3, top: 3),
          decoration: BoxDecoration(
            color: value ? p.accent : p.borderStrong,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: value ? p.accentGlow : const [],
          ),
          child: FDContainer(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: FlartColors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: FlartColor('rgba(0,0,0,0.25)'), blurRadius: 4, offset: Offset(0, 1))],
            ),
          ),
        ),
      ],
    );
  }
}

/// Rounded surface card used for page sections.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.highlighted = false,
    super.key,
  });

  final AppPalette palette;
  final Widget child;
  final EdgeInsets padding;

  /// Fire-red border and glow (for example an active Pro membership).
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDContainer(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: highlighted ? p.accentBorder : p.border, width: 1),
        boxShadow: highlighted ? p.accentGlow : p.cardShadow,
      ),
      cssStyle: const {'width': '100%', 'max-width': '100%', 'min-width': '0', 'box-sizing': 'border-box'},
      child: child,
    );
  }
}

/// Square icon badge: soft red wash, or the fire gradient when [fire].
class IconBadge extends StatelessWidget {
  const IconBadge({
    required this.icon,
    required this.palette,
    this.fire = false,
    this.size = 40,
    super.key,
  });

  final String icon;
  final AppPalette palette;
  final bool fire;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDContainer(
      width: size,
      height: size,
      cssStyle: const {'flex-shrink': '0'},
      decoration: BoxDecoration(
        color: fire ? null : p.accentSoft,
        gradient: fire ? p.fireGradient : null,
        borderRadius: BorderRadius.circular(AppRadius.md - 2),
        boxShadow: fire ? p.accentGlow : null,
      ),
      child: FDCenter(
        child: FDIcon(icon: icon, size: size * 0.5, color: fire ? p.onAccent : p.accent),
      ),
    );
  }
}

/// Title row for a section card: icon badge, title, subtitle, trailing action.
class CardTitle extends StatelessWidget {
  const CardTitle({
    required this.palette,
    required this.title,
    this.subtitle,
    this.icon,
    this.fireIcon = false,
    this.trailing,
    super.key,
  });

  final AppPalette palette;
  final String title;
  final String? subtitle;
  final String? icon;
  final bool fireIcon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDWrap(
      alignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 14,
      cssStyle: const {'width': '100%', 'max-width': '100%'},
      children: [
        FDRow(
          crossAxisAlignment: CrossAxisAlignment.center,
          cssStyle: const {'min-width': '0', 'max-width': '100%', 'flex': '1 1 280px'},
          spacing: 14,
          children: [
            if (icon != null) IconBadge(icon: icon!, palette: p, fire: fireIcon),
            Expanded(
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  FDText(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      letterSpacing: -0.3,
                      color: p.text,
                    ),
                  ),
                  if (subtitle != null)
                    FDText(
                      subtitle!,
                      style: TextStyle(fontSize: 13, fontFamily: AppFonts.body, height: 1.5, color: p.textMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Metric tile: label, big Space Grotesk number, optional icon.
class StatTile extends StatelessWidget {
  const StatTile({
    required this.palette,
    required this.label,
    required this.value,
    this.icon,
    this.highlight = false,
    super.key,
  });

  final AppPalette palette;
  final String label;
  final String value;
  final String? icon;

  /// Fire-red number and soft red fill.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return HoverLift(
      palette: p,
      lift: 3,
      radius: AppRadius.md,
      color: highlight ? p.accentSoft : p.surfaceAlt,
      bordered: highlight,
      padding: const EdgeInsets.all(16),
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          FDRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FDText(
                  label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, fontFamily: AppFonts.body, color: p.textMuted),
                ),
              ),
              if (icon != null) FDIcon(icon: icon, size: 18, color: highlight ? p.accent : p.textSubtle),
            ],
          ),
          FDText(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              fontFamily: AppFonts.display,
              letterSpacing: -0.6,
              color: highlight ? p.accent : p.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lays tiles out four across on wide screens, two across on mobile.
class TileGrid extends StatelessWidget {
  const TileGrid({required this.children, required this.isMobile, this.gap = 12, super.key});

  final List<Widget> children;
  final bool isMobile;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final perRow = isMobile ? 2 : children.length;
    final rows = <Widget>[];
    for (var start = 0; start < children.length; start += perRow) {
      final end = (start + perRow) > children.length ? children.length : start + perRow;
      rows.add(
        FDRow(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            for (var i = start; i < end; i++) Expanded(child: Reveal(index: i, child: children[i])),
          ],
        ),
      );
    }
    return FDColumn(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: rows);
  }
}

/// Inline notice strip with icon, message and an optional action.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    required this.palette,
    required this.icon,
    required this.text,
    this.action,
    this.accent = false,
    super.key,
  });

  final AppPalette palette;
  final String icon;
  final String text;
  final Widget? action;

  /// Soft red wash instead of the neutral fill.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDContainer(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: accent ? p.accentSoft : p.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accent ? p.accentBorder : p.border, width: 1),
      ),
      cssStyle: const {'width': '100%', 'box-sizing': 'border-box'},
      child: FDWrap(
        alignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        cssStyle: const {'width': '100%', 'max-width': '100%'},
        children: [
          FDRow(
            crossAxisAlignment: CrossAxisAlignment.center,
            cssStyle: const {'min-width': '0', 'max-width': '100%', 'flex': '1 1 260px'},
            spacing: 12,
            children: [
              FDIcon(icon: icon, size: 20, color: p.accent),
              Expanded(
                child: FDText(
                  text,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: accent ? FontWeight.w600 : FontWeight.w400,
                    fontFamily: AppFonts.body,
                    height: 1.5,
                    color: accent ? p.text : p.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// One-pixel hairline in the palette's border colour.
class Hairline extends StatelessWidget {
  const Hairline({required this.palette, this.vertical = 0, super.key});

  final AppPalette palette;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    return FDContainer(
      height: 1,
      margin: EdgeInsets.symmetric(vertical: vertical),
      color: palette.border,
      cssStyle: const {'width': '100%'},
    );
  }
}

/// Small neutral status pill (for example "Free plan", "Guest").
class SoftPill extends StatelessWidget {
  const SoftPill(this.text, {required this.palette, this.color, this.background, this.icon, super.key});

  final String text;
  final AppPalette palette;
  final FlartColor? color;
  final FlartColor? background;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final fg = color ?? p.textSecondary;
    return FDContainer(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? p.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: FDRow(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 5,
        children: [
          if (icon != null) FDIcon(icon: icon, size: 13, color: fg),
          FDText(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: fg),
          ),
        ],
      ),
    );
  }
}

import 'package:flartdart/flartdart.dart';

import 'app_theme.dart';

/// Entrance animation: fades and slides content up, staggered by [index].
/// Built on FlartDart's [FDAnimate].
class Reveal extends StatelessWidget {
  const Reveal({
    required this.child,
    this.index = 0,
    this.offsetY = 18,
    this.offsetX = 0,
    this.scale,
    this.duration = AppMotion.entrance,
    super.key,
  });

  final Widget child;
  final int index;
  final double offsetY;
  final double offsetX;
  final double? scale;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return FDAnimate(
      duration: duration,
      delay: AppMotion.staggerFor(index),
      slideY: offsetY,
      slideX: offsetX,
      startScale: scale,
      child: child,
    );
  }
}

/// Card surface that lifts, gains a deeper shadow and a fire-red edge on
/// hover. Uses FlartDart's [FDInkWell.onHover] and [FDAnimatedContainer]
/// (margin shift = lift without moving neighbours).
class HoverLift extends StatefulWidget {
  const HoverLift({
    required this.child,
    required this.palette,
    this.onTap,
    this.radius = AppRadius.md,
    this.padding,
    this.color,
    this.lift = 4,
    this.accentOnHover = true,
    this.bordered = true,
    super.key,
  });

  final Widget child;
  final AppPalette palette;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsets? padding;
  final FlartColor? color;
  final double lift;
  final bool accentOnHover;
  final bool bordered;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return FDInkWell(
      onTap: widget.onTap,
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      hoverColor: FlartColors.transparent,
      splashColor: FlartColors.transparent,
      borderRadius: BorderRadius.circular(widget.radius),
      child: FDAnimatedContainer(
        duration: AppMotion.medium,
        curve: Curves.fastOutSlowIn,
        margin: EdgeInsets.only(
          top: _hover ? 0 : widget.lift,
          bottom: _hover ? widget.lift : 0,
        ),
        padding: widget.padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: widget.color ?? p.surface,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.bordered
              ? Border.all(
                  color: _hover && widget.accentOnHover ? p.accentBorder : p.border,
                  width: 1,
                )
              : null,
          boxShadow: _hover ? p.liftShadow : p.cardShadow,
        ),
        child: widget.child,
      ),
    );
  }
}

enum FireButtonVariant { primary, inverse, ghost, soft }

/// Buttons. `primary` is fire red; `inverse` is black (white in dark mode);
/// `ghost` is outlined; `soft` is a light red wash. Hover colours come from
/// FlartDart's [FDElevatedButton.onHover].
class FireButton extends StatefulWidget {
  const FireButton({
    required this.label,
    required this.palette,
    this.onPressed,
    this.icon,
    this.variant = FireButtonVariant.primary,
    this.dense = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final AppPalette palette;
  final VoidCallback? onPressed;
  final String? icon;
  final FireButtonVariant variant;
  final bool dense;
  final bool expand;

  @override
  State<FireButton> createState() => _FireButtonState();
}

class _FireButtonState extends State<FireButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final (FlartColor bg, FlartColor fg, BorderSide? side) = switch (widget.variant) {
      FireButtonVariant.primary => (_hover ? p.accentHover : p.accent, p.onAccent, null),
      FireButtonVariant.inverse => (_hover ? p.accent : p.inverse, _hover ? p.onAccent : p.onInverse, null),
      FireButtonVariant.ghost => (
          _hover ? p.accentSoft : FlartColors.transparent,
          _hover ? p.accent : p.text,
          BorderSide(color: _hover ? p.accent : p.borderStrong, width: 1),
        ),
      FireButtonVariant.soft => (_hover ? p.accent : p.accentSoft, _hover ? p.onAccent : p.accent, null),
    };
    final size = widget.dense ? 12.0 : 14.0;

    final button = FDElevatedButton(
      onPressed: widget.onPressed,
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      style: ButtonStyle(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        side: side,
        shape: BorderRadius.circular(AppRadius.pill),
        padding: widget.dense
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w600,
          fontFamily: AppFonts.body,
        ),
      ),
      child: FDRow(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.icon != null) ...[
            FDIcon(icon: widget.icon, size: size + 3, color: fg),
            const FDSizedBox(width: 7),
          ],
          FDText(
            widget.label,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w600,
              fontFamily: AppFonts.body,
              color: fg,
              letterSpacing: 0.01,
            ),
          ),
        ],
      ),
    );

    return AnimatedScale(
      scale: _hover && widget.onPressed != null ? 1.03 : 1.0,
      duration: AppMotion.fast,
      curve: Curves.fastOutSlowIn,
      child: widget.expand
          ? FDContainer(cssStyle: const {'width': '100%', 'display': 'grid'}, child: button)
          : button,
    );
  }
}

/// Pulsing fire-red dot for "live" and "breaking" markers. FlartDart has no
/// infinite-loop animation widget, so this uses the `rm-pulse` keyframes
/// defined in web/index.html.
class LiveDot extends StatelessWidget {
  const LiveDot({required this.palette, this.size = 8, super.key});

  final AppPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FDElement(
      tag: 'span',
      attributes: const {'class': 'rm-pulse', 'aria-hidden': 'true'},
      styles: {
        'display': 'inline-block',
        'width': '${size}px',
        'height': '${size}px',
        'border-radius': '50%',
        'background': palette.accent.toString(),
        'flex': 'none',
      },
    );
  }
}

/// Small uppercase label used above sections and on cards.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {required this.palette, this.accent = false, super.key});

  final String text;
  final AppPalette palette;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return FDText(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        fontFamily: AppFonts.display,
        letterSpacing: 0.12,
        color: accent ? palette.accent : palette.textMuted,
      ),
    );
  }
}

/// Category tag pill.
class TagPill extends StatelessWidget {
  const TagPill(this.text, {required this.palette, this.solid = false, super.key});

  final String text;
  final AppPalette palette;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return FDContainer(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: solid ? palette.accent : palette.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: FDText(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          fontFamily: AppFonts.display,
          letterSpacing: 0.08,
          color: solid ? palette.onAccent : palette.accent,
        ),
      ),
    );
  }
}

import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/web_dom_helper.dart';

/// Shared building blocks for the overlays (modals, popovers, players):
/// a blurred backdrop, the dialog panel, a round close button, headers,
/// field labels, status banners, selectable tiles and link buttons.
///
/// Everything reads its colours from [AppPalette]. FlartDart has no blur
/// parameter, so the frosted backdrop uses `backdrop-filter` through
/// `cssStyle`; the backdrop fade uses the global `fadeIn` keyframes.

/// Success tint for status banners (the palette only has the solid colour).
FlartColor positiveSoft(AppPalette p) =>
    p.isDark ? const FlartColor('rgba(61, 214, 140, 0.12)') : const FlartColor('rgba(26, 158, 85, 0.10)');

FlartColor positiveBorder(AppPalette p) =>
    p.isDark ? const FlartColor('rgba(61, 214, 140, 0.40)') : const FlartColor('rgba(26, 158, 85, 0.35)');

/// Full-screen frosted backdrop. Tapping it calls [onDismiss].
Map<String, String> backdropCss({String zIndex = '1000', bool scroll = true}) => {
      'position': 'fixed',
      'top': '0',
      'left': '0',
      'right': '0',
      'bottom': '0',
      'z-index': zIndex,
      if (scroll) 'overflow-y': 'auto',
      'backdrop-filter': 'blur(10px) saturate(140%)',
      '-webkit-backdrop-filter': 'blur(10px) saturate(140%)',
      'animation': 'fadeIn 0.22s ease-out both',
    };

/// A centred modal dialog: frosted backdrop, `role="dialog"` element with
/// [dialogId], and the elevated rounded panel holding [child].
///
/// Set [animate] to false for dialogs whose id already gets the global
/// `spring-modal-in` CSS entrance (reader, subscription, interests); the
/// rest scale and fade in through FlartDart's [FDAnimate].
class ModalShell extends StatelessWidget {
  const ModalShell({
    required this.palette,
    required this.dialogId,
    required this.ariaLabel,
    required this.onDismiss,
    required this.maxWidth,
    required this.isMobile,
    required this.child,
    this.animate = true,
    this.padding,
    this.dialogAttributes,
    this.accentTop = true,
    super.key,
  });

  final AppPalette palette;
  final String dialogId;
  final String ariaLabel;
  final VoidCallback onDismiss;
  final double maxWidth;
  final bool isMobile;
  final Widget child;
  final bool animate;
  final EdgeInsets? padding;
  final Map<String, String>? dialogAttributes;

  /// Thin fire-gradient strip along the panel's top edge.
  final bool accentTop;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final panel = FDContainer(
      decoration: BoxDecoration(
        color: p.elevated,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border, width: 1),
        boxShadow: p.liftShadow,
      ),
      clipBehavior: Clip.antiAlias,
      cssStyle: const {
        'width': '100%',
        'max-width': '100%',
        'min-width': '0',
        'box-sizing': 'border-box',
        'position': 'relative',
      },
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        cssStyle: const {'width': '100%', 'min-width': '0'},
        children: [
          if (accentTop) FDContainer(height: 3, decoration: BoxDecoration(gradient: p.fireGradient)),
          FDSingleChildScrollView(
            cssStyle: {
              'max-height': isMobile ? 'calc(100vh - 24px)' : 'calc(100vh - 56px)',
              'overscroll-behavior': 'contain',
            },
            child: FDContainer(
              padding: padding ?? EdgeInsets.all(isMobile ? 20 : 32),
              cssStyle: const {
                'width': '100%',
                'max-width': '100%',
                'min-width': '0',
                'box-sizing': 'border-box',
                'overflow-wrap': 'break-word',
              },
              child: child,
            ),
          ),
        ],
      ),
    );

    return FDContainer(
      onClick: onDismiss,
      decoration: BoxDecoration(color: p.overlay),
      cssStyle: backdropCss(),
      child: FDCenter(
        cssStyle: const {
          'height': 'auto',
          'min-height': '100%',
          'align-items': 'safe center',
        },
        child: FDElement(
          tag: 'div',
          id: dialogId,
          attributes: {
            'role': 'dialog',
            'aria-modal': 'true',
            'aria-label': ariaLabel,
            ...?dialogAttributes,
          },
          styles: {
            'box-sizing': 'border-box',
            'width': isMobile ? 'calc(100% - 20px)' : 'min(${maxWidth.toInt()}px, calc(100% - 48px))',
            'max-width': 'calc(100vw - 20px)',
            'min-width': '0',
            'margin': isMobile ? '10px auto' : '28px auto',
            'cursor': 'default',
            'outline': 'none',
          },
          events: {
            'click': (dynamic e) => stopEventPropagation(e),
          },
          children: [
            if (animate)
              FDAnimate(
                duration: const Duration(milliseconds: 380),
                startScale: 0.94,
                slideY: 18,
                child: panel,
              )
            else
              panel,
          ],
        ),
      ),
    );
  }
}

/// Round icon button with a hover wash; the icon turns a quarter on hover.
class RoundIconButton extends StatefulWidget {
  const RoundIconButton({
    required this.palette,
    required this.onTap,
    required this.semanticLabel,
    this.icon = FDIcons.close,
    this.size = 38,
    this.spinOnHover = true,
    this.filled = false,
    super.key,
  });

  final AppPalette palette;
  final VoidCallback onTap;
  final String semanticLabel;
  final dynamic icon;
  final double size;
  final bool spinOnHover;

  /// Uses a surface fill instead of a hairline outline.
  final bool filled;

  @override
  State<RoundIconButton> createState() => _RoundIconButtonState();
}

class _RoundIconButtonState extends State<RoundIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return FDTooltip(
      message: widget.semanticLabel,
      child: FDInkWell(
        onTap: widget.onTap,
        onHover: (h) {
          if (h != _hover) setState(() => _hover = h);
        },
        hoverColor: FlartColors.transparent,
        splashColor: p.accentSoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: FDAnimatedContainer(
          duration: AppMotion.fast,
          curve: Curves.easeOut,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hover ? p.accentSoft : (widget.filled ? p.surfaceAlt : FlartColors.transparent),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: _hover ? p.accentBorder : (widget.filled ? p.surfaceAlt : p.border), width: 1),
          ),
          child: FDCenter(
            child: AnimatedRotation(
              turns: widget.spinOnHover && _hover ? 0.25 : 0,
              duration: AppMotion.medium,
              curve: Curves.fastOutSlowIn,
              child: FDIcon(
                icon: widget.icon,
                size: widget.size * 0.47,
                color: _hover ? p.accent : p.textMuted,
                semanticLabel: widget.semanticLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog title row: optional eyebrow, Times New Roman title, optional
/// subtitle, and the round close button.
class DialogHeader extends StatelessWidget {
  const DialogHeader({
    required this.palette,
    required this.title,
    required this.onClose,
    required this.closeLabel,
    this.subtitle,
    this.eyebrow,
    this.leading,
    this.isMobile = false,
    this.closeKey,
    super.key,
  });

  final AppPalette palette;
  final String title;
  final String? subtitle;
  final Widget? eyebrow;
  final Widget? leading;
  final VoidCallback onClose;
  final String closeLabel;
  final bool isMobile;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDColumn(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      cssStyle: const {'width': '100%', 'min-width': '0'},
      children: [
        FDRow(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            if (leading != null) leading!,
            Expanded(
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                cssStyle: const {'min-width': '0'},
                children: [
                  if (eyebrow != null) eyebrow!,
                  FDText(
                    title,
                    style: TextStyle(
                      fontSize: isMobile ? 21 : 25,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppFonts.display,
                      letterSpacing: -0.03,
                      height: 1.15,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
            RoundIconButton(
              key: closeKey,
              palette: p,
              onTap: onClose,
              semanticLabel: closeLabel,
            ),
          ],
        ),
        if (subtitle != null) ...[
          const FDSizedBox(height: 10),
          FDText(
            subtitle!,
            style: TextStyle(fontSize: 14, fontFamily: AppFonts.body, height: 1.55, color: p.textMuted),
          ),
        ],
      ],
    );
  }
}

/// Small form label with an optional trailing widget (e.g. "Forgot password?").
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {required this.palette, this.trailing, super.key});

  final String text;
  final AppPalette palette;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = FDText(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        fontFamily: AppFonts.body,
        color: palette.textSecondary,
      ),
    );
    if (trailing == null) return label;
    return FDRow(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      cssStyle: const {'width': '100%', 'flex-wrap': 'wrap', 'gap': '4px 8px'},
      children: [label, trailing!],
    );
  }
}

/// Inline text action that turns fire red on hover.
class TextAction extends StatefulWidget {
  const TextAction(
    this.label, {
    required this.palette,
    required this.onTap,
    this.color,
    this.hoverColor,
    this.fontSize = 13,
    this.weight = FontWeight.w600,
    this.icon,
    super.key,
  });

  final String label;
  final AppPalette palette;
  final VoidCallback onTap;
  final FlartColor? color;
  final FlartColor? hoverColor;
  final double fontSize;
  final FontWeight weight;
  final String? icon;

  @override
  State<TextAction> createState() => _TextActionState();
}

class _TextActionState extends State<TextAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final c = _hover ? (widget.hoverColor ?? p.accent) : (widget.color ?? p.textMuted);
    return FDInkWell(
      onTap: widget.onTap,
      onHover: (h) {
        if (h != _hover) setState(() => _hover = h);
      },
      hoverColor: FlartColors.transparent,
      splashColor: FlartColors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: FDRow(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 4,
        children: [
          if (widget.icon != null) FDIcon(icon: widget.icon, size: widget.fontSize + 2, color: c),
          FDText(
            widget.label,
            style: TextStyle(
              fontSize: widget.fontSize,
              fontWeight: widget.weight,
              fontFamily: AppFonts.body,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Error (fire red) or success (green) banner that slides in.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    required this.palette,
    required this.message,
    required this.isError,
    this.detail,
    super.key,
  });

  final AppPalette palette;
  final String message;
  final bool isError;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final fg = isError ? p.negative : p.positive;
    return FDAnimate(
      duration: AppMotion.medium,
      slideY: -8,
      child: FDContainer(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isError ? p.accentSoft : positiveSoft(p),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: isError ? p.accentBorder : positiveBorder(p), width: 1),
        ),
        child: FDRow(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            FDIcon(icon: isError ? 'error_outline' : 'check_circle', size: 18, color: fg),
            Expanded(
              child: FDColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  FDText(
                    message,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: fg, height: 1.45),
                  ),
                  if (detail != null)
                    FDText(
                      detail!,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, fontFamily: AppFonts.display, color: fg),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Card-style choice (plans, placements, editions, payment methods).
/// Selection and hover animate with [FDAnimatedContainer]; the selected
/// state gets a fire-red border, red wash and glow.
class SelectableTile extends StatefulWidget {
  const SelectableTile({
    required this.palette,
    required this.selected,
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = AppRadius.md,
    super.key,
  });

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  State<SelectableTile> createState() => _SelectableTileState();
}

class _SelectableTileState extends State<SelectableTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final sel = widget.selected;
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
        padding: widget.padding,
        decoration: BoxDecoration(
          color: sel ? p.accentSoft : (_hover ? p.surfaceAlt : p.surface),
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: sel ? p.accent : (_hover ? p.borderStrong : p.border),
            width: sel ? 2 : 1,
          ),
          boxShadow: sel ? p.accentGlow : (_hover ? p.cardShadow : const []),
        ),
        child: widget.child,
      ),
    );
  }
}

/// Circular check that pops in when [checked].
class CheckBadge extends StatelessWidget {
  const CheckBadge({required this.palette, required this.checked, this.size = 22, super.key});

  final AppPalette palette;
  final bool checked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return FDAnimatedContainer(
      duration: AppMotion.medium,
      curve: Curves.fastOutSlowIn,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: checked ? p.accent : FlartColors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: checked ? p.accent : p.borderStrong, width: 1.5),
      ),
      child: FDCenter(
        child: AnimatedScale(
          scale: checked ? 1 : 0,
          duration: AppMotion.medium,
          curve: Curves.fastOutSlowIn,
          child: FDIcon(icon: FDIcons.check, size: size * 0.62, color: p.onAccent),
        ),
      ),
    );
  }
}

enum FireLinkVariant { primary, inverse, ghost }

/// A real `<a target="_blank">` styled like [FireButton]. FlartDart's
/// buttons can't carry an href and [FDLinkText] has no button styling, so
/// this uses [FDElement] with hover events.
class FireLink extends StatefulWidget {
  const FireLink({
    required this.label,
    required this.url,
    required this.palette,
    this.variant = FireLinkVariant.primary,
    this.icon = 'arrow_outward',
    this.dense = false,
    super.key,
  });

  final String label;
  final String url;
  final AppPalette palette;
  final FireLinkVariant variant;
  final String? icon;
  final bool dense;

  @override
  State<FireLink> createState() => _FireLinkState();
}

class _FireLinkState extends State<FireLink> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final (FlartColor bg, FlartColor fg, FlartColor border) = switch (widget.variant) {
      FireLinkVariant.primary => (_hover ? p.accentHover : p.accent, p.onAccent, _hover ? p.accentHover : p.accent),
      FireLinkVariant.inverse => (_hover ? p.accent : p.inverse, _hover ? p.onAccent : p.onInverse, _hover ? p.accent : p.inverse),
      FireLinkVariant.ghost => (
          _hover ? p.accentSoft : FlartColors.transparent,
          _hover ? p.accent : p.text,
          _hover ? p.accent : p.borderStrong,
        ),
    };
    final size = widget.dense ? 12.0 : 14.0;
    return FDElement(
      tag: 'a',
      attributes: {
        'href': widget.url,
        'target': '_blank',
        'rel': 'noopener noreferrer',
      },
      styles: {
        'display': 'inline-flex',
        'align-items': 'center',
        'gap': '7px',
        'text-decoration': 'none',
        'cursor': 'pointer',
        'white-space': 'nowrap',
        'padding': widget.dense ? '7px 14px' : '12px 22px',
        'border-radius': '999px',
        'border': '1px solid $border',
        'background-color': bg.toString(),
        'color': fg.toString(),
        'font-family': AppFonts.body,
        'font-size': '${size}px',
        'font-weight': '600',
        'transition': 'background-color 0.16s ease, color 0.16s ease, transform 0.16s ease, box-shadow 0.2s ease',
        'transform': _hover ? 'translateY(-1px) scale(1.03)' : 'none',
        'box-shadow': _hover && widget.variant == FireLinkVariant.primary
            ? '0 8px 22px ${p.accentBorder}'
            : 'none',
      },
      events: {
        'mouseenter': (dynamic _) => setState(() => _hover = true),
        'mouseleave': (dynamic _) => setState(() => _hover = false),
        'click': (dynamic e) => stopEventPropagation(e),
      },
      children: [
        FDText(
          widget.label,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, fontFamily: AppFonts.body, color: fg),
        ),
        if (widget.icon != null) FDIcon(icon: widget.icon, size: size + 2, color: fg),
      ],
    );
  }
}

/// Section title used inside dialogs.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {required this.palette, this.trailing, this.size = 17, super.key});

  final String text;
  final AppPalette palette;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final title = FDText(
      text,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        fontFamily: AppFonts.display,
        letterSpacing: -0.02,
        color: palette.text,
      ),
    );
    if (trailing == null) return title;
    return FDRow(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 10,
      children: [Expanded(child: title), trailing!],
    );
  }
}

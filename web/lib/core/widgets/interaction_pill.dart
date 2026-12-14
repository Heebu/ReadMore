import 'package:flartdart/flartdart.dart';
import '../theme/app_theme.dart';
import '../utils/web_dom_helper.dart';

/// Rounded action pill (Save, Later, Like, Share). Inactive pills are a quiet
/// grey wash; active pills turn fire red and their icon pops (AnimatedScale).
///
/// [isActive] defaults to "the caller passed a colour other than grey", so
/// older call sites that only switch [color] keep working.
class InteractionPill extends StatelessWidget {
  final dynamic icon;
  final String label;
  final FlartColor color;
  final VoidCallback onTap;
  final bool isDarkMode;
  final bool? isActive;
  final String? id;

  const InteractionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.isDarkMode = true,
    this.isActive,
    this.id,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(isDarkMode);
    final active = isActive ?? color.toString() != FlartColors.grey.toString();
    final fg = active ? p.accent : p.textMuted;

    return InkGuard(
      id: id,
      label: label,
      onTap: onTap,
      child: FDAnimatedContainer(
        duration: AppMotion.medium,
        curve: Curves.fastOutSlowIn,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? p.accentSoft : p.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: active ? p.accentBorder : FlartColors.transparent, width: 1),
        ),
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 6,
          children: [
            AnimatedScale(
              scale: active ? 1.18 : 1.0,
              duration: AppMotion.medium,
              curve: Curves.bounceOut,
              child: FDIcon(icon: icon, size: 15, color: fg),
            ),
            FDText(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: AppFonts.body,
                color: active ? p.accent : p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clickable region nested inside a tappable card. It runs [onTap] without
/// letting the click reach the card, and also stops `mousedown` / `mouseup`
/// from bubbling: [FDInkWell] (used by `HoverLift`) paints the pressed
/// element's inline background on those events, which would otherwise wipe
/// the background of pills and buttons inside the card.
///
/// With [onTap] null the guard only shields the press events and lets the
/// click through, so the parent card still opens.
class InkGuard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? id;
  final String? label;

  const InkGuard({required this.child, this.onTap, this.id, this.label, super.key});

  @override
  Widget build(BuildContext context) {
    return FDElement(
      tag: 'div',
      id: id,
      attributes: {
        if (onTap != null) 'role': 'button',
        if (onTap != null) 'tabindex': '0',
        if (label != null) 'aria-label': label!,
      },
      styles: {
        'display': 'inline-block',
        'cursor': 'pointer',
        'max-width': '100%',
      },
      events: {
        'mousedown': (dynamic e) => stopEventPropagation(e),
        'mouseup': (dynamic e) => stopEventPropagation(e),
        if (onTap != null)
          'click': (dynamic e) {
            stopEventPropagation(e);
            onTap!();
          },
      },
      children: [child],
    );
  }
}

import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/utils/web_dom_helper.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'overlay_kit.dart';

/// Modal for tuning user interests and topics to steer algorithmic feed personalization.
class InterestsModal extends StatefulWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const InterestsModal({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  State<InterestsModal> createState() => _InterestsModalState();
}

class _InterestsModalState extends State<InterestsModal> {
  Object? _keySub;

  @override
  void initState() {
    super.initState();
    _keySub = addWindowKeyDownListener((key, _) {
      if (key == 'Escape') {
        widget.vm.closeInterestsModal();
      }
    });
  }

  @override
  void dispose() {
    removeWindowKeyDownListener(_keySub);
    _keySub = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final isMobile = widget.isMobile;
    final p = AppPalette.of(vm.isDarkMode);
    final interests = vm.allAvailableInterests;
    final selectedCount = interests.where(vm.userInterests.contains).length;

    return ModalShell(
      palette: p,
      // Entrance comes from the global `spring-modal-in` rule for this id.
      animate: false,
      dialogId: 'interests-modal-dialog',
      ariaLabel: 'Choose your topics',
      onDismiss: () => vm.closeInterestsModal(),
      maxWidth: 600,
      isMobile: isMobile,
      child: FDColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        cssStyle: const {'width': '100%', 'min-width': '0', 'max-width': '100%'},
        children: [
          DialogHeader(
            palette: p,
            isMobile: isMobile,
            eyebrow: Eyebrow('Personalise', palette: p, accent: true),
            title: 'Choose your topics',
            subtitle: 'Pick what you care about and we\'ll weight your For You feed towards it.',
            onClose: () => vm.closeInterestsModal(),
            closeLabel: 'Close topics selector',
            closeKey: const ValueKey('interests-close-btn'),
          ),
          const FDSizedBox(height: 22),
          FDWrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < interests.length; i++)
                Reveal(
                  index: i,
                  offsetY: 10,
                  scale: 0.9,
                  child: _InterestChip(
                    label: interests[i],
                    selected: vm.userInterests.contains(interests[i]),
                    palette: p,
                    onTap: () => vm.toggleInterest(interests[i]),
                  ),
                ),
            ],
          ),
          const FDSizedBox(height: 26),
          FDRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 12,
            cssStyle: const {'flex-wrap': 'wrap'},
            children: [
              FDText(
                selectedCount == 1 ? '1 topic selected' : '$selectedCount topics selected',
                style: TextStyle(fontSize: 13, fontFamily: AppFonts.body, color: p.textMuted),
              ),
              FireButton(
                label: 'Save and update feed',
                icon: FDIcons.check,
                palette: p,
                expand: isMobile,
                onPressed: () => vm.closeInterestsModal(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Topic chip: fills fire red when selected, with an animated check.
class _InterestChip extends StatefulWidget {
  const _InterestChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  State<_InterestChip> createState() => _InterestChipState();
}

class _InterestChipState extends State<_InterestChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final sel = widget.selected;
    final fg = sel ? p.onAccent : (_hover ? p.accent : p.text);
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
        padding: EdgeInsets.only(left: sel ? 10 : 16, right: 16, top: 9, bottom: 9),
        decoration: BoxDecoration(
          color: sel ? p.accent : (_hover ? p.accentSoft : p.surfaceAlt),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: sel ? p.accent : (_hover ? p.accentBorder : p.border), width: 1),
          boxShadow: sel ? p.accentGlow : const [],
        ),
        child: FDRow(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 6,
          children: [
            if (sel)
              AnimatedScale(
                scale: 1,
                duration: AppMotion.fast,
                child: FDIcon(icon: FDIcons.check, size: 15, color: p.onAccent),
              ),
            FDText(
              widget.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                fontFamily: AppFonts.body,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

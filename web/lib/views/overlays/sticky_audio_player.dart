import 'package:flartdart/flartdart.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion_widgets.dart';
import '../../core/widgets/audio_waveform_visualizer.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import 'overlay_kit.dart';

/// Persistent bottom player for the daily morning briefing podcast: a
/// floating frosted bar with a fire-red play button and progress track.
class StickyAudioPlayer extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const StickyAudioPlayer({
    required this.vm,
    required this.isMobile,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(vm.isDarkMode);
    final progress = vm.briefingProgress.clamp(0.0, 1.0);

    return FDContainer(
      id: 'sticky-audio-player',
      cssStyle: {
        'position': 'fixed',
        'bottom': isMobile ? '8px' : '16px',
        'left': '50%',
        'transform': 'translateX(-50%)',
        'width': isMobile ? 'calc(100% - 16px)' : 'min(980px, calc(100% - 32px))',
        'box-sizing': 'border-box',
        'z-index': '900',
      },
      child: Reveal(
        offsetY: 40,
        child: FDContainer(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: vm.isDarkMode ? const FlartColor('rgba(24, 24, 24, 0.86)') : const FlartColor('rgba(255, 255, 255, 0.88)'),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: p.border, width: 1),
            boxShadow: p.liftShadow,
          ),
          // FlartDart has no blur parameter: frosted glass via CSS.
          cssStyle: const {
            'backdrop-filter': 'blur(16px) saturate(160%)',
            '-webkit-backdrop-filter': 'blur(16px) saturate(160%)',
          },
          child: FDColumn(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Thin progress line across the top on mobile.
              if (isMobile)
                FDContainer(
                  height: 3,
                  decoration: BoxDecoration(color: p.surfaceAlt),
                  child: FDContainer(
                    height: 3,
                    decoration: BoxDecoration(gradient: p.fireGradient),
                    cssStyle: {
                      'width': '${(progress * 100).toStringAsFixed(1)}%',
                      'transition': 'width 0.4s ease-out',
                    },
                  ),
                ),
              FDContainer(
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 18, vertical: isMobile ? 10 : 12),
                child: FDRow(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  spacing: isMobile ? 10 : 16,
                  children: [
                    _PlayButton(
                      key: const ValueKey('sticky-briefing-toggle'),
                      palette: p,
                      isPlaying: vm.isBriefingPlaying,
                      size: isMobile ? 40 : 46,
                      onTap: () => vm.toggleBriefingPlaying(),
                    ),
                    Expanded(
                      child: FDColumn(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        cssStyle: const {'min-width': '0'},
                        children: [
                          FDRow(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: 8,
                            children: [
                              if (vm.isBriefingPlaying) LiveDot(palette: p, size: 7),
                              Expanded(
                                child: FDText(
                                  'Morning briefing',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: isMobile ? 14 : 15,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: AppFonts.display,
                                    letterSpacing: -0.01,
                                    color: p.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          FDText(
                            isMobile
                                ? 'Ep 142 · 5 min · ${vm.briefingElapsedFormatted}'
                                : 'Episode 142 · 5 min · AI-narrated',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontFamily: AppFonts.body, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (!isMobile) ...[
                      AudioWaveformVisualizer(isPlaying: vm.isBriefingPlaying, color: p.accent),
                      FDRow(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        spacing: 10,
                        children: [
                          _time(p, vm.briefingElapsedFormatted),
                          FDContainer(
                            width: 220,
                            height: 5,
                            decoration: BoxDecoration(
                              color: p.surfaceAlt,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: FDContainer(
                              height: 5,
                              decoration: BoxDecoration(
                                gradient: p.fireGradient,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              cssStyle: {
                                'width': '${(progress * 100).clamp(2.0, 100.0).toStringAsFixed(1)}%',
                                'transition': 'width 0.4s ease-out',
                              },
                            ),
                          ),
                          _time(p, vm.briefingTotalFormatted),
                        ],
                      ),
                    ],
                    RoundIconButton(
                      key: const ValueKey('sticky-briefing-close'),
                      palette: p,
                      size: 34,
                      onTap: () => vm.closeBottomBriefing(),
                      semanticLabel: 'Close morning briefing',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _time(AppPalette p, String text) => FDText(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFamily: AppFonts.display,
          color: p.textMuted,
        ),
      );
}

/// Fire-red play/pause button that grows and glows on hover.
class _PlayButton extends StatefulWidget {
  const _PlayButton({
    required this.palette,
    required this.isPlaying,
    required this.size,
    required this.onTap,
    super.key,
  });

  final AppPalette palette;
  final bool isPlaying;
  final double size;
  final VoidCallback onTap;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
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
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: AnimatedScale(
        scale: _hover ? 1.08 : 1,
        duration: AppMotion.fast,
        curve: Curves.fastOutSlowIn,
        child: FDAnimatedContainer(
          duration: AppMotion.medium,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hover ? p.accentHover : p.accent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: p.accentGlow,
          ),
          child: FDCenter(
            child: FDIcon(
              icon: widget.isPlaying ? FDIcons.pause : FDIcons.play_arrow,
              size: widget.size * 0.5,
              color: p.onAccent,
              semanticLabel: widget.isPlaying ? 'Pause morning briefing' : 'Play morning briefing',
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps `overlay_kit.dart` import meaningful for shared tokens.
// ignore: unused_element
FlartColor _unused(AppPalette p) => positiveSoft(p);

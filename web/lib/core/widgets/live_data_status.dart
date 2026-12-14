import 'package:flartdart/flartdart.dart';
import '../theme/app_theme.dart';
import '../../viewmodels/news_app_viewmodel.dart';
import '../config/app_config.dart';

/// Small muted line used for data attribution ("Weather: Open-Meteo") and
/// for loading / unavailable notes inside live widgets.
class LiveDataNote extends StatelessWidget {
  final String text;
  final bool isDarkMode;
  final bool italic;

  const LiveDataNote({
    required this.text,
    required this.isDarkMode,
    this.italic = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return FDText(
      text,
      style: TextStyle(
        fontSize: 10,
        fontFamily: AppFonts.display,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        letterSpacing: 0.02,
        color: AppPalette.of(isDarkMode).textMuted,
      ),
    );
  }
}

/// Page-level banner that tells readers the truth about what they are seeing:
/// - "Sample content — not real news" while the fictional sample catalog is
///   on screen (debug/demo sample mode only), and
/// - an offline notice with a Retry action when the backend is unreachable
///   (real stories already loaded stay on screen; nothing is invented).
class FeedStatusBanner extends StatelessWidget {
  final NewsAppViewModel vm;
  final bool isMobile;

  const FeedStatusBanner({required this.vm, this.isMobile = false, super.key});

  @override
  Widget build(BuildContext context) {
    final showSample = vm.isShowingSampleData;
    final showOffline = vm.isOffline;
    if (!showSample && !showOffline) return const FDSizedBox(height: 0);

    final String message;
    if (showSample) {
      message = showOffline
          ? '$kSampleContentLabel. The ReadMore service is unreachable, so demo stories are shown.'
          : '$kSampleContentLabel.';
    } else {
      message = vm.sampleArticles.isEmpty
          ? "You're offline — we couldn't reach ReadMore to load the latest stories."
          : "You're offline — showing stories loaded earlier. Some sections may be out of date.";
    }

    return FDContainer(
      key: const ValueKey('feed-status-banner'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 28, vertical: 8),
      decoration: BoxDecoration(
        color: showSample ? const FlartColor('#FDE68A') : const FlartColor('#7F1D1D'),
      ),
      cssStyle: const {'box-sizing': 'border-box'},
      child: FDWrap(
        alignment: MainAxisAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          FDElement(
            tag: 'span',
            attributes: const {'role': 'status'},
            children: [
              FDText(
                message,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppFonts.display,
                  color: showSample ? const FlartColor('#111111') : FlartColors.white,
                ),
              ),
            ],
          ),
          if (showOffline || showSample)
            FDGestureDetector(
              key: const ValueKey('feed-status-retry'),
              onTap: vm.isRetrying ? null : () => vm.retrySync(),
              child: FDContainer(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: showSample ? const FlartColor('#111111') : FlartColors.white,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: FDText(
                  vm.isRetrying ? 'Retrying…' : (showSample ? 'Try live data' : 'RETRY'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    fontFamily: AppFonts.display,
                    letterSpacing: 0.08,
                    color: showSample ? FlartColors.white : const FlartColor('#7F1D1D'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

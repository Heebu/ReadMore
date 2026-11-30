import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../core/config/app_config.dart';

/// Wraps Google Mobile Ads (AdMob) SDK lifecycle cleanly across mobile and desktop/test targets.
class AdMobService {
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  Future<void> init() async {
    if (_isInitialized || !AppConfig.supportsAdMob) return;
    try {
      await MobileAds.instance.initialize();
      _isInitialized = true;
    } catch (e) {
      debugPrint('AdMob init skipped: $e');
    }
  }

  /// Creates and loads a [BannerAd] on Android/iOS, or returns null when unsupported.
  BannerAd? createAndLoadBanner({
    AdSize size = AdSize.banner,
    void Function(Ad ad)? onLoaded,
    void Function(Ad ad, LoadAdError error)? onFailed,
  }) {
    if (!AppConfig.supportsAdMob) return null;
    try {
      final ad = BannerAd(
        adUnitId: AppConfig.bannerAdUnitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) => onLoaded?.call(ad),
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            onFailed?.call(ad, error);
          },
        ),
      );
      ad.load();
      return ad;
    } catch (_) {
      return null;
    }
  }
}

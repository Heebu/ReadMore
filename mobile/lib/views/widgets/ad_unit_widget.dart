import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../viewmodels/ads_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Hybrid advertisement slot combining live Google AdMob banners and backend
/// manual [SponsoredAd] campaigns, automatically hidden for Pro Ad-Free users.
class HybridAdSlot extends StatelessWidget {
  final AdPlacement placement;
  final String category;
  final bool preferAdMob;

  const HybridAdSlot({
    required this.placement,
    this.category = 'all',
    this.preferAdMob = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    if (auth.isAdFree) {
      return const SizedBox.shrink();
    }

    final adsVm = context.watch<AdsViewModel>();
    final isDark = auth.isDarkMode;
    final manualAd = adsVm.pickAd(placement: placement, category: category);

    if (preferAdMob && AppConfig.supportsAdMob) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AdMobBannerBox(adsVm: adsVm, isDark: isDark),
          if (manualAd != null) ...[
            SizedBox(height: 8.h),
            _ManualSponsoredCard(ad: manualAd, isDark: isDark, adsVm: adsVm),
          ],
        ],
      );
    }

    if (manualAd == null) {
      return AppConfig.supportsAdMob
          ? _AdMobBannerBox(adsVm: adsVm, isDark: isDark)
          : const SizedBox.shrink();
    }

    return _ManualSponsoredCard(ad: manualAd, isDark: isDark, adsVm: adsVm);
  }
}

class _AdMobBannerBox extends StatefulWidget {
  final AdsViewModel adsVm;
  final bool isDark;

  const _AdMobBannerBox({required this.adsVm, required this.isDark});

  @override
  State<_AdMobBannerBox> createState() => _AdMobBannerBoxState();
}

class _AdMobBannerBoxState extends State<_AdMobBannerBox> {
  BannerAd? _bannerAd;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _bannerAd = widget.adsVm.adMobService.createAndLoadBanner(
      onLoaded: (_) {
        if (mounted) setState(() => _loaded = true);
      },
      onFailed: (_, _) {
        if (mounted) setState(() => _loaded = false);
      },
    );
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _bannerAd == null) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: EdgeInsets.symmetric(vertical: 6.h),
      padding: EdgeInsets.all(6.w),
      decoration: BoxDecoration(
        color: AppColors.paperSecondary(widget.isDark),
        border: Border.all(color: AppColors.rule(widget.isDark)),
      ),
      child: Column(
        children: [
          Text(
            'ADVERTISEMENT • GOOGLE ADMOB',
            style: AppTypography.deskLabel(
              fontSize: 8.5.sp.clamp(8, 10),
              color: AppColors.textMuted,
            ),
          ),
          SizedBox(height: 4.h),
          SizedBox(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          ),
        ],
      ),
    );
  }
}

class _ManualSponsoredCard extends StatelessWidget {
  final SponsoredAd ad;
  final bool isDark;
  final AdsViewModel adsVm;

  const _ManualSponsoredCard({
    required this.ad,
    required this.isDark,
    required this.adsVm,
  });

  Future<void> _openTarget(BuildContext context) async {
    await adsVm.recordAdClick(ad.id);
    final uri = Uri.tryParse(ad.targetUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(isDark);
    final subInk = AppColors.inkSecondary(isDark);
    final badge = ad.format == AdFormat.googleAdSense
        ? 'GOOGLE ADS • PARTNER NOTICE'
        : 'SPONSORED DISPATCH';

    return InkWell(
      onTap: () => _openTarget(context),
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 6.h),
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.paperSecondary(isDark),
          border: Border.all(color: AppColors.rule(isDark)),
          borderRadius: BorderRadius.circular(2.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    badge,
                    style: AppTypography.deskLabel(
                      fontSize: 9.sp.clamp(8, 11),
                      color: AppColors.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 6.w),
                Flexible(
                  child: Text(
                    ad.sponsorName.toUpperCase(),
                    style: AppTypography.deskLabel(
                      fontSize: 9.sp.clamp(8, 11),
                      color: subInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6.h),
            Text(
              ad.title,
              style: AppTypography.displayHeadline(
                fontSize: 16.sp.clamp(14, 19),
                color: ink,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              ad.description,
              style: AppTypography.editorialBody(
                fontSize: 13.sp.clamp(12, 15),
                color: subInk,
                height: 1.45,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: 10.h),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(2.r),
                ),
                child: Text(
                  '${ad.callToAction.toUpperCase()} ↗',
                  style: AppTypography.deskLabel(
                    fontSize: 10.sp.clamp(9, 12),
                    color: isDark ? AppColors.inkBlack : AppColors.paperWhite,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

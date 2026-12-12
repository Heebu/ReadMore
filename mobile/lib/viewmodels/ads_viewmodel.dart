import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/services/admob_service.dart';
import '../data/services/news_repository.dart';
import 'safe_change_notifier.dart';

/// Provider ViewModel orchestrating hybrid Google AdMob units and backend manual SponsoredAds.
class AdsViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final AdMobService _adMobService;

  List<SponsoredAd> _ads = const [];
  bool _isPublishing = false;

  AdsViewModel({
    required this._repository,
    AdMobService? adMobService,
  }) : _adMobService = adMobService ?? AdMobService() {
    // Real cached ads, or the fictional sample sponsors in sample mode only.
    _ads = List.of(_repository.getFallbackAds());
  }

  List<SponsoredAd> get ads => _ads;
  bool get isPublishing => _isPublishing;
  AdMobService get adMobService => _adMobService;

  Future<void> syncAds() async {
    _ads = await _repository.fetchSponsoredAdsAsync();
    notifyListeners();
  }

  /// Selects an active backend SponsoredAd matching [placement] and optional [category].
  SponsoredAd? pickAd({
    required AdPlacement placement,
    String category = 'all',
  }) {
    final active =
        _ads.where((a) => a.isActive && a.placement == placement).toList();
    if (active.isEmpty) return null;
    final targeted = active
        .where((a) =>
            a.targetCategory.toLowerCase() == category.toLowerCase() ||
            a.targetCategory.toLowerCase() == 'all')
        .toList();
    return targeted.isNotEmpty ? targeted.first : active.first;
  }

  Future<void> recordAdClick(String adId) async {
    final idx = _ads.indexWhere((a) => a.id == adId);
    if (idx != -1) {
      final old = _ads[idx];
      _ads = [
        ..._ads.sublist(0, idx),
        old.copyWith(clicks: old.clicks + 1),
        ..._ads.sublist(idx + 1),
      ];
      notifyListeners();
    }
    await _repository.recordAdClickAsync(adId);
  }

  /// Submits a campaign via `POST /api/ads` (sign-in required). The result's
  /// `value` is the server status: `active` or `pending_review`.
  Future<ApiResult<String>> publishCampaign(SponsoredAd ad) async {
    _isPublishing = true;
    notifyListeners();
    final result = await _repository.createAdCampaignAsync(ad);
    if (result.ok && result.value != 'pending_review') {
      _ads = [ad, ..._ads];
    }
    _isPublishing = false;
    notifyListeners();
    return result;
  }
}

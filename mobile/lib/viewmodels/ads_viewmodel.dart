import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/mock/mock_data.dart';
import '../data/services/admob_service.dart';
import '../data/services/news_repository.dart';
import 'safe_change_notifier.dart';

/// Provider ViewModel orchestrating hybrid Google AdMob units and backend manual SponsoredAds.
class AdsViewModel extends ChangeNotifier with SafeChangeNotifier {
  final NewsRepository _repository;
  final AdMobService _adMobService;

  List<SponsoredAd> _ads = List.of(MobileMockData.initialAds);
  bool _isPublishing = false;

  AdsViewModel({
    required this._repository,
    AdMobService? adMobService,
  }) : _adMobService = adMobService ?? AdMobService();

  List<SponsoredAd> get ads => _ads;
  bool get isPublishing => _isPublishing;
  AdMobService get adMobService => _adMobService;

  Future<void> syncAds() async {
    final loaded = await _repository.fetchSponsoredAdsAsync();
    if (loaded.isNotEmpty) {
      _ads = loaded;
      notifyListeners();
    }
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

  Future<bool> publishCampaign(SponsoredAd ad) async {
    _isPublishing = true;
    notifyListeners();
    _ads = [ad, ..._ads];
    final ok = await _repository.createAdCampaignAsync(ad);
    _isPublishing = false;
    notifyListeners();
    return ok;
  }
}

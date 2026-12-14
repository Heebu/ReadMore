import 'dart:async';
import 'package:flartdart/flartdart.dart';
import '../core/utils/web_dom_helper.dart';
import 'package:news_models/news_models.dart';
import '../data/mock_data.dart';
import '../data/services/news_service.dart';
export '../data/services/api_news_service.dart' show WidgetLoadState;

/// Central ViewModel managing all ReadMore state, business logic,
/// collection updates, backend synchronization, and reactive notifications following MVVM.
class NewsAppViewModel extends ChangeNotifier {
  final NewsService _service;

  NewsAppViewModel({NewsService? service})
      : _service = service ?? ApiNewsService() {
    _comments = List.of(_service.getComments('default'));
    _ads = List.of(_service.getSponsoredAds());
    _currentUser = null;
    _isAuthenticated = false;
    _initApiSync();
  }

  bool get isBackendConnected =>
      _service is ApiNewsService && (_service).isBackendConnected;

  /// True while fictional sample content (not real news) is on screen:
  /// always for [MockNewsService], and for [ApiNewsService] only in sample
  /// mode until the backend first answers.
  bool get isShowingSampleData {
    final service = _service;
    if (service is ApiNewsService) return service.isShowingSampleData;
    return service is MockNewsService;
  }

  /// True when the last sync could not reach the backend. Real stories that
  /// were already loaded stay on screen; nothing is invented in their place.
  bool get isOffline {
    final service = _service;
    return service is ApiNewsService && service.isOffline;
  }

  /// True until the first sync attempt finishes (initial loading state).
  bool get isInitialLoading {
    final service = _service;
    return service is ApiNewsService && !service.hasCompletedSync;
  }

  bool _isRetrying = false;
  bool get isRetrying => _isRetrying;

  void _initApiSync() {
    if (_service is! ApiNewsService) return;
    final api = _service;

    // 1. Sync public feeds, widgets, clusters, ads, comments, notifications
    _syncFeeds(api);

    // 2. Restore existing JWT session if user previously signed in
    _bootstrapAuthSession(api);
  }

  Future<void> _syncFeeds(ApiNewsService api) async {
    await api.syncAllAsync(city: _selectedCity, interests: _userInterests);
    _ads = List.of(_service.getSponsoredAds());
    final activeId = _activeReadingArticle?.id ?? 'default';
    final sessionPosted = _comments
        .where((c) => c.articleId == activeId && (c.id.startsWith('c-') || c.id.startsWith('cmt_')))
        .toList();
    _comments = _dedupeComments([...sessionPosted, ..._service.getComments(activeId)]);
    _refreshUnreadBadge();
    notifyListeners();
  }

  /// Retries reaching the backend after an offline state.
  Future<void> retrySync() async {
    final service = _service;
    if (service is! ApiNewsService || _isRetrying) return;
    _isRetrying = true;
    notifyListeners();
    await _syncFeeds(service);
    if (_selectedMarketSector != 'All') {
      await service.fetchMarketTickersAsync(sector: _selectedMarketSector);
    }
    _isRetrying = false;
    notifyListeners();
  }

  Future<void> _bootstrapAuthSession(ApiNewsService api) async {
    if (api.wasExplicitlySignedOut) {
      _currentUser = null;
      _isAuthenticated = false;
      notifyListeners();
      return;
    }

    User? user;
    if (api.authToken != null && api.authToken!.isNotEmpty) {
      user = await api.fetchCurrentUserAsync();
    }

    if (user != null) {
      _applyAuthenticatedUser(user);
      await _syncUserCollections(api);
    } else {
      _currentUser = null;
      _isAuthenticated = false;
      notifyListeners();
    }
  }

  void _applyAuthenticatedUser(User user) {
    _currentUser = user;
    _isAuthenticated = true;
    _isDarkMode = user.preferences.darkMode;
    final city = user.preferences.locationCity;
    if (city != null && city.isNotEmpty) {
      _selectedCity = city;
      final syncedEdition = _editionForCity(city);
      if (syncedEdition != null) {
        _selectedEdition = syncedEdition;
      }
    }
    final availableLower = {for (final i in availableInterests) i.toLowerCase(): i};
    final matchedTopics = user.preferences.followedTopics
        .map((t) => availableLower[t.toLowerCase()])
        .whereType<String>()
        .toSet();
    if (matchedTopics.isNotEmpty) {
      _userInterests
        ..clear()
        ..addAll(matchedTopics);
    }
    notifyListeners();
  }

  Future<void> _syncUserCollections(ApiNewsService api) async {
    final results = await Future.wait([
      api.fetchBookmarksAsync(),
      api.fetchReadLaterAsync(),
    ]);
    // Per-reader read state for notifications now that we have a token.
    api.fetchNotificationsAsync().then((_) {
      _refreshUnreadBadge();
      notifyListeners();
    });
    final bookmarks = results[0];
    final readLater = results[1];
    if (bookmarks != null) {
      _bookmarkedIds
        ..clear()
        ..addAll(bookmarks.map((a) => a.id));
    }
    if (readLater != null) {
      _readLaterIds
        ..clear()
        ..addAll(readLater.map((a) => a.id));
    }
    notifyListeners();
  }

  void _refreshUnreadBadge() {
    _hasUnreadNotifications = notifications.any((n) => !n.isRead);
  }

  Future<void> refreshAllFeeds() async {
    if (_service is ApiNewsService) {
      final api = _service;
      await api.refreshFeedsAsync();
      _ads = List.of(_service.getSponsoredAds());
      notifyListeners();
    }
  }

  // ==========================================
  // NAVIGATION & ROUTING
  // ==========================================
  String _activeScreen = 'headlines';
  String get activeScreen => _activeScreen;

  String _selectedCategory = 'top';
  String get selectedCategory => _selectedCategory;

  String _selectedCity = 'New York';
  String get selectedCity => _selectedCity;

  String _selectedMarketSector = 'All';
  String get selectedMarketSector => _selectedMarketSector;

  String _libraryTab = 'bookmarks';
  String get libraryTab => _libraryTab;

  static String? _editionForCity(String city) {
    switch (city.trim().toLowerCase()) {
      case 'new york':
      case 'san francisco':
        return 'United States';
      case 'london':
        return 'United Kingdom';
      case 'lagos':
        return 'Nigeria';
      case 'tokyo':
        return 'Japan';
      case 'paris':
        return 'European Union';
      default:
        return null;
    }
  }

  void setActiveScreen(String screen) {
    final screenChanged = _activeScreen != screen;
    final clearingFrontPageSearch = screen == 'headlines' && _searchQuery.isNotEmpty;
    if (screenChanged || clearingFrontPageSearch) {
      _activeScreen = screen;
      if (screen == 'headlines') {
        _selectedCategory = 'top';
        if (_searchQuery.isNotEmpty) {
          _searchQuery = '';
          _searchRequestSeq++;
        }
      }
      notifyListeners();
      if (screenChanged && _service is ApiNewsService) {
        final api = _service;
        if (screen == 'for_you') {
          api
              .fetchForYouAsync(
                topics: _userInterests,
                city: _selectedCity,
                country: _selectedEdition,
              )
              .then((_) => notifyListeners());
        } else if (screen == 'local') {
          api.fetchLocalNewsAsync(city: _selectedCity).then((_) => notifyListeners());
        } else if (screen == 'markets') {
          api.fetchMarketTickersAsync(sector: _selectedMarketSector).then((_) => notifyListeners());
        } else if (screen == 'library') {
          _syncUserCollections(api);
        }
      }
    }
  }

  void setCategory(String category) {
    final normalized = category.toLowerCase();
    if (normalized == 'for_you' || normalized == 'for-you') {
      _activeScreen = 'for_you';
      notifyListeners();
      if (_service is ApiNewsService) {
        (_service)
            .fetchForYouAsync(
              topics: _userInterests,
              city: _selectedCity,
              country: _selectedEdition,
            )
            .then((_) => notifyListeners());
      }
      return;
    }
    if (normalized == 'local') {
      _activeScreen = 'local';
      notifyListeners();
      if (_service is ApiNewsService) {
        (_service)
            .fetchLocalNewsAsync(city: _selectedCity)
            .then((_) => notifyListeners());
      }
      return;
    }
    _selectedCategory = category;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).fetchArticlesAsync(category: category).then((_) {
        notifyListeners();
      });
    }
  }
  void setSelectedCategory(String category) => setCategory(category);

  void setCity(String city) {
    _selectedCity = city;
    final syncedEdition = _editionForCity(city);
    if (syncedEdition != null) {
      _selectedEdition = syncedEdition;
    }
    notifyListeners();
    if (_service is ApiNewsService) {
      final api = _service;
      Future.wait([
        api.fetchWeatherAsync(city),
        api.fetchLocalNewsAsync(city: city),
      ]).then((_) {
        notifyListeners();
      });
    }
  }
  void setSelectedCity(String city) => setCity(city);

  void setMarketSector(String sector) {
    _selectedMarketSector = sector;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).fetchMarketTickersAsync(sector: sector).then((_) {
        notifyListeners();
      });
    }
  }
  void setSelectedMarketSector(String sector) => setMarketSector(sector);

  void setLibraryTab(String tab) {
    _libraryTab = tab;
    notifyListeners();
  }

  // ==========================================
  // SEARCH & EXPLORE
  // ==========================================
  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  String _selectedSourceFilter = 'all';
  String get selectedSourceFilter => _selectedSourceFilter;

  String _sortBy = 'latest';
  String get sortBy => _sortBy;

  int _searchRequestSeq = 0;

  void setSearchQuery(String query) {
    _searchQuery = query;
    if (query.trim().isNotEmpty && _activeScreen != 'explore') {
      _activeScreen = 'explore';
    }
    final seq = ++_searchRequestSeq;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service)
          .fetchArticlesAsync(
            query: query.trim().isNotEmpty ? query : null,
            source: _selectedSourceFilter,
            sortBy: _sortBy,
          )
          .then((_) {
        if (seq == _searchRequestSeq) {
          notifyListeners();
        }
      });
    }
  }

  void clearSearchQuery() {
    setSearchQuery('');
  }

  void setSortBy(String sort) {
    _sortBy = sort;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service)
          .fetchArticlesAsync(
            category: _activeScreen == 'explore' ? null : _selectedCategory,
            query: _searchQuery.trim().isNotEmpty ? _searchQuery : null,
            source: _selectedSourceFilter,
            sortBy: sort,
          )
          .then((_) => notifyListeners());
    }
  }

  void setSourceFilter(String source) {
    _selectedSourceFilter = source;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service)
          .fetchArticlesAsync(
            category: _activeScreen == 'explore' ? null : _selectedCategory,
            query: _searchQuery.trim().isNotEmpty ? _searchQuery : null,
            source: source,
            sortBy: _sortBy,
          )
          .then((_) => notifyListeners());
    }
  }

  // ==========================================
  // USER AUTHENTICATION & PROFILE
  // ==========================================
  User? _currentUser;
  bool _isAuthenticated = false;
  bool _isAuthLoading = false;
  String? _authError;
  String? _authSuccessMessage;
  String? _devResetCodeHint;
  String _resetEmail = '';
  String? _profileStatusMessage;

  bool get isAuthenticated => _isAuthenticated && _currentUser != null;
  User get currentUser => _currentUser ?? WebMockData.guestUser;
  bool get isAuthLoading => _isAuthLoading;
  String? get authError => _authError;
  String? get authSuccessMessage => _authSuccessMessage;
  String? get devResetCodeHint => _devResetCodeHint;
  String? get profileStatusMessage => _profileStatusMessage;

  void clearAuthFeedback({bool notify = true}) {
    final hadFeedback = _authError != null || _authSuccessMessage != null || _devResetCodeHint != null;
    _authError = null;
    _authSuccessMessage = null;
    _devResetCodeHint = null;
    if (notify && hadFeedback) {
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() async {
    _isAuthLoading = true;
    _authError = null;
    _authSuccessMessage = null;
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      final res = await api.loginWithGoogleAsync(
        email: 'alex.rivera@readmore.org',
        displayName: 'Alex Rivera',
        avatarUrl: WebMockData.mockUser.avatarUrl,
      );
      _isAuthLoading = false;
      if (res != null && res['error'] != null) {
        _authError = res['error'] as String;
        notifyListeners();
        return;
      }
      if (res != null && res['user'] is Map<String, dynamic>) {
        try {
          _showAuthModal = false;
          _applyAuthenticatedUser(User.fromJson(res['user'] as Map<String, dynamic>));
          await _syncUserCollections(api);
          return;
        } catch (_) {}
      }
    }

    _isAuthLoading = false;
    if (!isShowingSampleData) {
      _authError ??= _offlineAuthError;
      notifyListeners();
      return;
    }
    // Offline fallback (sample/demo mode only)
    _currentUser = WebMockData.mockUser.copyWith(
      displayName: 'Alex Rivera',
      email: 'alex.rivera@readmore.org',
      role: 'user',
    );
    _isAuthenticated = true;
    _showAuthModal = false;
    notifyListeners();
  }

  Future<void> signInWithEmail(String email, String password) async {
    if (email.trim().isEmpty || !email.contains('@')) {
      _authError = 'Please enter a valid email address.';
      notifyListeners();
      return;
    }
    if (password.isEmpty) {
      _authError = 'Please enter your password.';
      notifyListeners();
      return;
    }

    _isAuthLoading = true;
    _authError = null;
    _authSuccessMessage = null;
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      final res = await api.loginAsync(email.trim(), password);
      _isAuthLoading = false;

      if (res != null && res['error'] != null) {
        _authError = res['error'] as String;
        notifyListeners();
        return;
      }

      if (res != null && res['user'] is Map<String, dynamic>) {
        try {
          _showAuthModal = false;
          _applyAuthenticatedUser(User.fromJson(res['user'] as Map<String, dynamic>));
          await _syncUserCollections(api);
          return;
        } catch (_) {}
      }
    }

    _isAuthLoading = false;
    if (!isShowingSampleData) {
      _authError ??= _offlineAuthError;
      notifyListeners();
      return;
    }
    // Offline fallback when backend is unreachable (sample/demo mode only)
    final name = email.contains('@') ? email.split('@').first : 'Reader';
    _currentUser = User(
      id: 'usr-${DateTime.now().millisecondsSinceEpoch}',
      email: email.trim(),
      displayName: name.isNotEmpty ? name[0].toUpperCase() + name.substring(1) : 'Reader',
      role: 'user',
      createdAt: DateTime.now(),
      subscriptionTier: 'free',
      adFreeEnabled: false,
      readingStreakDays: 1,
      articlesReadCount: 1,
    );
    _isAuthenticated = true;
    _showAuthModal = false;
    notifyListeners();
  }

  Future<void> signUp(String name, String email, String password) async {
    if (name.trim().isEmpty) {
      _authError = 'Please enter your full name.';
      notifyListeners();
      return;
    }
    if (email.trim().isEmpty || !email.contains('@')) {
      _authError = 'Please enter a valid email address.';
      notifyListeners();
      return;
    }
    if (password.length < 8) {
      _authError = 'Password must be at least 8 characters long.';
      notifyListeners();
      return;
    }

    _isAuthLoading = true;
    _authError = null;
    _authSuccessMessage = null;
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      final res = await api.registerAsync(email.trim(), password, name.trim());
      _isAuthLoading = false;

      if (res != null && res['error'] != null) {
        _authError = res['error'] as String;
        notifyListeners();
        return;
      }

      if (res != null && res['user'] is Map<String, dynamic>) {
        try {
          _showAuthModal = false;
          _applyAuthenticatedUser(User.fromJson(res['user'] as Map<String, dynamic>));
          await _syncUserCollections(api);
          return;
        } catch (_) {}
      }
    }

    _isAuthLoading = false;
    if (!isShowingSampleData) {
      _authError ??= _offlineAuthError;
      notifyListeners();
      return;
    }
    // Offline fallback (sample/demo mode only)
    _currentUser = User(
      id: 'usr-${DateTime.now().millisecondsSinceEpoch}',
      email: email.trim(),
      displayName: name.isNotEmpty ? name : 'New Reader',
      role: 'user',
      createdAt: DateTime.now(),
      subscriptionTier: 'free',
      adFreeEnabled: false,
      readingStreakDays: 1,
      articlesReadCount: 0,
    );
    _isAuthenticated = true;
    _showAuthModal = false;
    notifyListeners();
  }

  static const String _offlineAuthError =
      "Couldn't reach ReadMore right now. Check your connection and try again.";

  Future<bool> requestPasswordReset(String email) async {
    if (email.trim().isEmpty || !email.contains('@')) {
      _authError = 'Please enter a valid account email address.';
      notifyListeners();
      return false;
    }

    _isAuthLoading = true;
    _authError = null;
    _authSuccessMessage = null;
    _devResetCodeHint = null;
    notifyListeners();

    if (_service is ApiNewsService) {
      _resetEmail = email.trim();
      final res = await (_service).requestPasswordResetAsync(email.trim());
      _isAuthLoading = false;
      if (res == null) {
        _authError = 'Backend unreachable. Start server on port 8085 to reset password.';
        notifyListeners();
        return false;
      }
      if (res['error'] != null) {
        _authError = res['error'] as String;
        notifyListeners();
        return false;
      }
      _authSuccessMessage = res['message'] as String? ?? 'Reset code issued.';
      _devResetCodeHint = res['devResetCode'] as String?;
      notifyListeners();
      return true;
    }

    _isAuthLoading = false;
    _authError = 'Password reset requires active backend connection.';
    notifyListeners();
    return false;
  }

  Future<bool> confirmPasswordReset(String code, String newPassword) async {
    if (code.trim().isEmpty || newPassword.length < 8) {
      _authError = 'Enter your 6-digit code and a new password (8+ characters).';
      notifyListeners();
      return false;
    }

    _isAuthLoading = true;
    _authError = null;
    _authSuccessMessage = null;
    notifyListeners();

    if (_service is ApiNewsService) {
      final res = await (_service).resetPasswordAsync(
        email: _resetEmail,
        token: code.trim(),
        newPassword: newPassword,
      );
      _isAuthLoading = false;
      if (res == null) {
        _authError = 'Backend unreachable.';
        notifyListeners();
        return false;
      }
      if (res['error'] != null) {
        _authError = res['error'] as String;
        notifyListeners();
        return false;
      }
      _authSuccessMessage = res['message'] as String? ?? 'Password reset! Please sign in.';
      _devResetCodeHint = null;
      notifyListeners();
      return true;
    }

    _isAuthLoading = false;
    return false;
  }

  Future<void> changePassword(String currentPassword, String newPassword) async {
    if (newPassword.length < 8) {
      _profileStatusMessage = 'Error: New password must be at least 8 characters.';
      notifyListeners();
      return;
    }
    if (_service is ApiNewsService) {
      final res = await (_service).changePasswordAsync(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (res == null) {
        _profileStatusMessage = 'Error: Could not reach backend server.';
      } else if (res['error'] != null) {
        _profileStatusMessage = 'Error: ${res['error']}';
      } else {
        _profileStatusMessage = '✓ ${res['message'] ?? 'Password updated cleanly.'}';
      }
      notifyListeners();
    }
  }

  void signOut() {
    _isAuthenticated = false;
    _currentUser = null;
    _bookmarkedIds.clear();
    _readLaterIds.clear();
    _likedIds.clear();
    _readingHistoryIds.clear();
    _profileStatusMessage = null;
    _isAudioPlaying = false;
    _stopAudioTimer();
    if (_service is ApiNewsService) {
      (_service).markSignedOut();
    }
    notifyListeners();
  }

  void updateUserProfile({
    String? displayName,
    String? locationCity,
    bool? audioAutoplay,
    bool? breakingAlerts,
    bool? dailyBriefing,
  }) {
    if (_currentUser == null) return;
    final curPrefs = _currentUser!.preferences;
    final updatedPrefs = curPrefs.copyWith(
      locationCity: locationCity,
      audioAutoplay: audioAutoplay,
      enableBreakingAlerts: breakingAlerts,
      enableDailyBriefing: dailyBriefing,
    );
    _currentUser = _currentUser!.copyWith(
      displayName: displayName,
      preferences: updatedPrefs,
    );
    if (locationCity != null && locationCity.isNotEmpty) {
      _selectedCity = locationCity;
      final syncedEdition = _editionForCity(locationCity);
      if (syncedEdition != null) {
        _selectedEdition = syncedEdition;
      }
    }
    if (displayName != null) {
      _profileStatusMessage = '✓ Profile & preferences saved.';
    }
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      final syncedEdition = (locationCity != null && locationCity.isNotEmpty)
          ? _editionForCity(locationCity)
          : null;
      api
          .updatePreferencesAsync(
            displayName: displayName,
            locationCity: locationCity,
            locationCountry: syncedEdition,
            audioAutoplay: audioAutoplay,
            enableBreakingAlerts: breakingAlerts,
            enableDailyBriefing: dailyBriefing,
          )
          .then((serverUser) {
        if (serverUser != null) {
          _currentUser = serverUser;
          notifyListeners();
        }
      });
      if (locationCity != null && locationCity.isNotEmpty) {
        api.fetchWeatherAsync(locationCity).then((_) => notifyListeners());
        api
            .fetchForYouAsync(
              topics: _userInterests,
              city: locationCity,
              country: _selectedEdition,
            )
            .then((_) => notifyListeners());
      }
    }
  }

  // ==========================================
  // PRO SUBSCRIPTION SYSTEM
  // ==========================================
  void upgradeToPro({String plan = 'annual', String paymentMethod = 'Google Pay'}) {
    if (!isAuthenticated) {
      _showSubscriptionModal = false;
      openAuthModal(tab: 'signin');
      return;
    }
    _currentUser = currentUser.copyWith(
      subscriptionTier: 'pro',
      adFreeEnabled: true,
    );
    _showSubscriptionModal = false;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).upgradeSubscriptionAsync(
        plan: plan,
        paymentMethod: paymentMethod,
      );
    }
  }

  void cancelSubscription() {
    _currentUser = currentUser.copyWith(
      subscriptionTier: 'free',
      adFreeEnabled: false,
    );
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).cancelSubscriptionAsync();
    }
  }

  void toggleAdFree() {
    if (currentUser.isPro) {
      _currentUser = currentUser.copyWith(
        adFreeEnabled: !currentUser.adFreeEnabled,
      );
      notifyListeners();
      if (_service is ApiNewsService) {
        (_service).toggleAdFreeAsync();
      }
    }
  }

  // ==========================================
  // DYNAMIC ADS SYSTEM
  // ==========================================
  late List<SponsoredAd> _ads;
  List<SponsoredAd> get ads => List.unmodifiable(_ads);

  bool get showAds => !(isAuthenticated && currentUser.isPro && currentUser.adFreeEnabled);

  SponsoredAd? getLeaderboardAd({String? category}) {
    final active = _ads.where((a) => a.isActive && a.placement == AdPlacement.leaderboardBanner).toList();
    if (active.isEmpty) return null;
    if (category != null && category != 'top' && category != 'all') {
      final matched = active.where((a) => a.targetCategory == 'all' || a.targetCategory == category).toList();
      if (matched.isNotEmpty) return matched.first;
    }
    return active.first;
  }

  SponsoredAd? getInFeedNativeAd({String? category}) {
    final active = _ads.where((a) => a.isActive && a.placement == AdPlacement.inFeedNative).toList();
    if (active.isEmpty) return null;
    if (category != null && category != 'top' && category != 'all') {
      final matched = active.where((a) => a.targetCategory == 'all' || a.targetCategory == category).toList();
      if (matched.isNotEmpty) return matched.first;
    }
    return active.first;
  }

  SponsoredAd? getSidebarAd({String? category}) {
    final active = _ads.where((a) => a.isActive && a.placement == AdPlacement.sidebarRectangle).toList();
    if (active.isEmpty) return null;
    if (category != null && category != 'top' && category != 'all') {
      final matched = active.where((a) => a.targetCategory == 'all' || a.targetCategory == category).toList();
      if (matched.isNotEmpty) return matched.first;
    }
    return active.first;
  }

  void recordAdClick(String adId) {
    final idx = _ads.indexWhere((a) => a.id == adId);
    if (idx != -1) {
      final old = _ads[idx];
      _ads[idx] = old.copyWith(clicks: old.clicks + 1);
      notifyListeners();
    }
    if (_service is ApiNewsService) {
      (_service).recordAdClickAsync(adId);
    }
  }

  bool _isPublishingAd = false;
  bool get isPublishingAd => _isPublishingAd;
  String? _adPublishMessage;
  bool _adPublishIsError = false;
  String? get adPublishMessage => _adPublishMessage;
  bool get adPublishIsError => _adPublishIsError;

  void clearAdPublishMessage() {
    if (_adPublishMessage != null) {
      _adPublishMessage = null;
      notifyListeners();
    }
  }

  /// Submits a campaign (POST /api/ads, sign-in required). Returns true when
  /// the server accepted it. A `pending_review` campaign is not shown until a
  /// moderator approves it.
  Future<bool> publishNewAdCampaign(SponsoredAd ad) async {
    final service = _service;
    if (service is! ApiNewsService) {
      // Sample/test service: local preview only.
      _ads.insert(0, ad);
      _showAdPublisherModal = false;
      notifyListeners();
      return true;
    }
    if (!isAuthenticated) {
      openAuthModal(tab: 'signin');
      return false;
    }
    _isPublishingAd = true;
    _adPublishMessage = null;
    notifyListeners();
    final result = await service.createAdCampaignAsync(ad);
    _isPublishingAd = false;
    if (result.needsSignIn) {
      _adPublishMessage = null;
      openAuthModal(tab: 'signin');
      return false;
    }
    if (!result.ok) {
      _adPublishIsError = true;
      _adPublishMessage = result.userMessage;
      notifyListeners();
      return false;
    }
    _adPublishIsError = false;
    if (result.data == 'pending_review') {
      _adPublishMessage = 'Submitted for review — it will go live once approved.';
    } else {
      _adPublishMessage = 'Campaign is live.';
      _ads = List.of(service.getSponsoredAds());
      _showAdPublisherModal = false;
    }
    notifyListeners();
    return true;
  }

  // ==========================================
  // MODALS & OVERLAYS CONTROLS
  // ==========================================
  void _closeActiveOverlays({
    bool keepReader = false,
    bool keepFullCoverage = false,
    bool keepAuth = false,
    bool keepSubscription = false,
    bool keepAdPublisher = false,
    bool keepInterests = false,
    bool keepEdition = false,
    bool keepNotifications = false,
  }) {
    if (!keepReader) {
      _activeReadingArticle = null;
      _isAudioPlaying = false;
      _newCommentDraft = '';
      _stopAudioTimer();
    }
    if (!keepFullCoverage) {
      _showFullCoverageModal = false;
    }
    if (!keepAuth) {
      _showAuthModal = false;
      _authError = null;
      _authSuccessMessage = null;
      _devResetCodeHint = null;
    }
    if (!keepSubscription) {
      _showSubscriptionModal = false;
    }
    if (!keepAdPublisher) {
      _showAdPublisherModal = false;
    }
    if (!keepInterests) {
      _showInterestsModal = false;
    }
    if (!keepEdition) {
      _showEditionModal = false;
    }
    if (!keepNotifications) {
      _showNotificationsModal = false;
    }
  }

  bool _showAuthModal = false;
  String _authModalTab = 'signin';
  bool get showAuthModal => _showAuthModal;
  String get authModalTab => _authModalTab;

  /// Opens the sign-in modal. [keepReader] leaves an open article underneath
  /// so the reader returns to it after signing in (e.g. to comment).
  void openAuthModal({String tab = 'signin', bool keepReader = false}) {
    _closeActiveOverlays(keepAuth: true, keepReader: keepReader);
    _authModalTab = tab;
    _authError = null;
    _authSuccessMessage = null;
    _devResetCodeHint = null;
    _showAuthModal = true;
    notifyListeners();
  }

  void closeAuthModal() {
    _showAuthModal = false;
    _authError = null;
    _authSuccessMessage = null;
    _devResetCodeHint = null;
    notifyListeners();
  }

  bool _showSubscriptionModal = false;
  bool get showSubscriptionModal => _showSubscriptionModal;

  void openSubscriptionModal() {
    _closeActiveOverlays(keepSubscription: true);
    _showSubscriptionModal = true;
    notifyListeners();
  }

  void closeSubscriptionModal() {
    _showSubscriptionModal = false;
    notifyListeners();
  }

  bool _showAdPublisherModal = false;
  bool get showAdPublisherModal => _showAdPublisherModal;

  void openAdPublisherModal() {
    _closeActiveOverlays(keepAdPublisher: true);
    _adPublishMessage = null;
    _showAdPublisherModal = true;
    notifyListeners();
  }

  void closeAdPublisherModal() {
    _showAdPublisherModal = false;
    notifyListeners();
  }

  // ==========================================
  // PERSONALIZATION & USER PROFILE
  // ==========================================
  final double _serendipityLevel = 0.3;
  double get serendipityLevel => _serendipityLevel;

  final Set<String> _userInterests = {
    'Artificial Intelligence',
    'Clean Energy',
    'Wall Street',
    'Space Exploration',
    'Cryptocurrency',
  };
  Set<String> get userInterests => Set.unmodifiable(_userInterests);

  void toggleInterest(String interest) {
    if (_userInterests.contains(interest)) {
      _userInterests.remove(interest);
    } else {
      _userInterests.add(interest);
    }
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      api.updatePreferencesAsync(followedTopics: _userInterests.toList());
      api.fetchForYouAsync(topics: _userInterests, city: _selectedCity).then((_) => notifyListeners());
    }
  }

  // ==========================================
  // USER COLLECTIONS (END-TO-END REACTIVE STATE)
  // ==========================================
  final Set<String> _bookmarkedIds = {};
  Set<String> get bookmarkedIds => Set.unmodifiable(_bookmarkedIds);

  final Set<String> _readLaterIds = {};
  Set<String> get readLaterIds => Set.unmodifiable(_readLaterIds);

  final Set<String> _likedIds = {};
  Set<String> get likedIds => Set.unmodifiable(_likedIds);

  final List<String> _readingHistoryIds = [];
  List<String> get readingHistoryIds => List.unmodifiable(_readingHistoryIds);

  final Set<String> _marketWatchlist = {'BTC/USD', 'NVDA', 'AAPL'};
  Set<String> get marketWatchlist => Set.unmodifiable(_marketWatchlist);

  bool isBookmarked(String id) => _bookmarkedIds.contains(id);
  bool isReadLater(String id) => _readLaterIds.contains(id);
  bool isLiked(String id) => _likedIds.contains(id);
  bool isWatched(String symbol) => _marketWatchlist.contains(symbol);

  void toggleBookmark(String id) {
    final wasBookmarked = _bookmarkedIds.contains(id);
    if (wasBookmarked) {
      _bookmarkedIds.remove(id);
    } else {
      _bookmarkedIds.add(id);
    }
    notifyListeners();
    if (_service is ApiNewsService) {
      final api = _service;
      if (wasBookmarked) {
        api.removeBookmarkAsync(id);
      } else {
        api.saveBookmarkAsync(id);
      }
    }
  }

  void toggleReadLater(String id) {
    final wasInQueue = _readLaterIds.contains(id);
    if (wasInQueue) {
      _readLaterIds.remove(id);
    } else {
      _readLaterIds.add(id);
    }
    notifyListeners();
    if (_service is ApiNewsService) {
      final api = _service;
      if (wasInQueue) {
        api.removeReadLaterAsync(id);
      } else {
        api.saveReadLaterAsync(id);
      }
    }
  }

  void toggleLike(String id) {
    final isNowLiked = !_likedIds.contains(id);
    if (isNowLiked) {
      _likedIds.add(id);
    } else {
      _likedIds.remove(id);
    }
    notifyListeners();
    if (_service is ApiNewsService && isNowLiked) {
      (_service).recordInteractionAsync(id, 'like');
    }
  }

  void toggleWatchlist(String symbol) {
    if (_marketWatchlist.contains(symbol)) {
      _marketWatchlist.remove(symbol);
    } else {
      _marketWatchlist.add(symbol);
    }
    notifyListeners();
  }

  void clearReadingHistory() {
    _readingHistoryIds.clear();
    notifyListeners();
  }

  // ==========================================
  // ACTIVE READER VIEW & AUDIO TTS
  // ==========================================
  Article? _activeReadingArticle;
  Article? get activeReadingArticle => _activeReadingArticle;

  double _readerFontSize = 16.0;
  double get readerFontSize => _readerFontSize;

  bool _isAudioPlaying = false;
  bool get isAudioPlaying => _isAudioPlaying;

  double _audioProgress = 0.0;
  double get audioProgress => _audioProgress;

  double _audioSpeed = 1.0;
  double get audioSpeed => _audioSpeed;

  Timer? _audioTimer;
  Timer? _briefingTimer;

  late List<ArticleComment> _comments;
  List<ArticleComment> get comments => List.unmodifiable(_comments);

  List<ArticleComment> _dedupeComments(List<ArticleComment> list) {
    final seenIds = <String>{};
    final result = <ArticleComment>[];
    for (final c in list) {
      if (seenIds.add(c.id)) {
        result.add(c);
      }
    }
    return result;
  }

  void _startAudioTimer() {
    _stopAudioTimer();
    _audioTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isAudioPlaying || _activeReadingArticle == null) {
        _stopAudioTimer();
        return;
      }
      final totalSeconds = (_activeReadingArticle!.readTimeMinutes * 60).clamp(60, 900);
      final step = _audioSpeed / totalSeconds;
      _audioProgress = (_audioProgress + step).clamp(0.0, 1.0);
      if (_audioProgress >= 1.0) {
        _isAudioPlaying = false;
        _stopAudioTimer();
      }
      notifyListeners();
    });
  }

  void _stopAudioTimer() {
    _audioTimer?.cancel();
    _audioTimer = null;
  }

  void openArticleReader(Article article) {
    _closeActiveOverlays(keepReader: true);
    _activeReadingArticle = article;
    _audioProgress = 0.0;
    _newCommentDraft = '';
    _isAudioPlaying = isAuthenticated && currentUser.preferences.audioAutoplay;
    if (_isAudioPlaying) {
      _startAudioTimer();
    } else {
      _stopAudioTimer();
    }
    _readingHistoryIds.remove(article.id);
    _readingHistoryIds.insert(0, article.id);
    _setCommentStatus(null);
    _comments = _dedupeComments(_service.getComments(article.id));
    notifyListeners();

    if (_service is ApiNewsService) {
      final api = _service;
      api.recordInteractionAsync(article.id, 'click', dwellTimeSeconds: 30).then((updatedUser) {
        if (updatedUser != null && _currentUser != null) {
          _currentUser = updatedUser;
          notifyListeners();
        }
      });
      api.fetchArticleByIdAsync(article.id).then((fresh) {
        if (fresh != null && _activeReadingArticle?.id == article.id) {
          _activeReadingArticle = fresh;
          notifyListeners();
        }
      });
      api.fetchCommentsAsync(article.id).then((fetchedComments) {
        if (_activeReadingArticle?.id == article.id) {
          final sessionPosted = _comments
              .where((c) => c.articleId == article.id && (c.id.startsWith('c-') || c.id.startsWith('cmt_')))
              .toList();
          _comments = _dedupeComments([...sessionPosted, ...fetchedComments]);
          notifyListeners();
        }
      });
    }
  }

  Future<void> openArticleById(String articleId) async {
    Article? match;
    final candidates = <Article>[
      ..._service.getArticles(),
      ...breakingArticles,
      ...trendingArticles,
      ...personalizedArticles,
      ...localArticles,
      if (fullCoverageCluster != null) fullCoverageCluster!.primaryArticle,
      ...?fullCoverageCluster?.alternativePerspectives,
    ];
    for (final a in candidates) {
      if (a.id == articleId) {
        match = a;
        break;
      }
    }
    if (match == null && _service is ApiNewsService) {
      final api = _service;
      match = api.getCachedArticleById(articleId);
      match ??= await api.fetchArticleByIdAsync(articleId);
    }
    if (match != null) {
      openArticleReader(match);
    } else if (candidates.isNotEmpty) {
      openArticleReader(candidates.first);
    }
  }

  void closeArticleReader() {
    _activeReadingArticle = null;
    _isAudioPlaying = false;
    _newCommentDraft = '';
    _stopAudioTimer();
    notifyListeners();
  }

  void nextArticle() {
    if (_activeReadingArticle == null) return;
    final allArticles = _dedupeArticles(_service.getArticles());
    final currentIndex = allArticles.indexWhere((a) => a.id == _activeReadingArticle!.id);
    if (currentIndex != -1 && currentIndex < allArticles.length - 1) {
      openArticleReader(allArticles[currentIndex + 1]);
    } else if (allArticles.isNotEmpty) {
      openArticleReader(allArticles.first);
    }
  }

  void prevArticle() {
    if (_activeReadingArticle == null) return;
    final allArticles = _dedupeArticles(_service.getArticles());
    final currentIndex = allArticles.indexWhere((a) => a.id == _activeReadingArticle!.id);
    if (currentIndex > 0) {
      openArticleReader(allArticles[currentIndex - 1]);
    } else if (allArticles.isNotEmpty) {
      openArticleReader(allArticles.last);
    }
  }

  int get activeArticleIndex {
    if (_activeReadingArticle == null) return -1;
    final all = _dedupeArticles(_service.getArticles());
    return all.indexWhere((a) => a.id == _activeReadingArticle!.id);
  }

  int get totalArticlesCount => _dedupeArticles(_service.getArticles()).length;

  void adjustReaderFontSize(double delta) {
    final next = _readerFontSize + delta;
    if (next >= 12.0 && next <= 26.0) {
      _readerFontSize = next;
      notifyListeners();
    }
  }

  void toggleArticleAudio() {
    _isAudioPlaying = !_isAudioPlaying;
    if (_isAudioPlaying) {
      if (_audioProgress >= 1.0) _audioProgress = 0.0;
      _startAudioTimer();
    } else {
      _stopAudioTimer();
    }
    notifyListeners();
  }

  void cycleAudioSpeed() {
    if (_audioSpeed == 1.0) {
      _audioSpeed = 1.25;
    } else if (_audioSpeed == 1.25) {
      _audioSpeed = 1.5;
    } else {
      _audioSpeed = 1.0;
    }
    notifyListeners();
  }

  String? _commentStatusMessage;
  bool _commentStatusIsError = false;
  bool _isPostingComment = false;

  /// Feedback shown under the comment box (spam rejection, rate limit,
  /// report acknowledgement, ...).
  String? get commentStatusMessage => _commentStatusMessage;
  bool get commentStatusIsError => _commentStatusIsError;
  bool get isPostingComment => _isPostingComment;

  void _setCommentStatus(String? message, {bool isError = false}) {
    _commentStatusMessage = message;
    _commentStatusIsError = isError;
  }

  /// Guests must sign in to post, like, delete or report comments.
  void _promptSignInForComments() {
    _setCommentStatus(null);
    openAuthModal(tab: 'signin', keepReader: true);
  }

  void openSignInForComments() => _promptSignInForComments();

  bool get _isLiveService => _service is ApiNewsService;

  void addComment(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (_isLiveService && !isAuthenticated) {
      _newCommentDraft = trimmed;
      _promptSignInForComments();
      return;
    }
    final articleId = _activeReadingArticle?.id ?? 'default';
    final authorName = isAuthenticated && _currentUser != null
        ? _currentUser!.displayName
        : 'Guest Reader';
    final avatar = _currentUser?.avatarUrl ??
        'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=128&q=80';

    final localComment = ArticleComment(
      id: 'c-${DateTime.now().microsecondsSinceEpoch}',
      articleId: articleId,
      author: authorName,
      avatarUrl: avatar,
      text: trimmed,
      timeAgo: 'Just now',
    );
    _comments = _dedupeComments([localComment, ..._comments]);
    _setCommentStatus(null);
    notifyListeners();

    final service = _service;
    if (service is ApiNewsService) {
      _isPostingComment = true;
      service
          .submitCommentAsync(
            articleId,
            author: authorName,
            avatarUrl: avatar,
            text: trimmed,
          )
          .then((result) {
        _isPostingComment = false;
        final stillOpen = (_activeReadingArticle?.id ?? 'default') == articleId;
        final saved = result.data;
        if (result.ok && saved != null) {
          if (stillOpen) {
            final updated = _comments.map((c) => c.id == localComment.id ? saved : c).toList();
            _comments = _dedupeComments(updated);
          }
          notifyListeners();
          return;
        }
        if (service.isShowingSampleData && (result.isNetworkError || result.needsSignIn)) {
          // Offline demo/sample mode: keep the comment on this device only.
          _setCommentStatus('Sample mode: this comment is only stored on this device.');
          notifyListeners();
          return;
        }
        // Rejected: take the optimistic comment back out and restore the draft.
        _comments = _comments.where((c) => c.id != localComment.id).toList();
        if (stillOpen && _newCommentDraft.isEmpty) _newCommentDraft = trimmed;
        if (result.needsSignIn) {
          _promptSignInForComments();
          return;
        }
        _setCommentStatus(result.userMessage, isError: true);
        notifyListeners();
      });
    }
  }

  void toggleCommentLike(String commentId) {
    if (_isLiveService && !isAuthenticated) {
      _promptSignInForComments();
      return;
    }
    final idx = _comments.indexWhere((c) => c.id == commentId);
    void flip() {
      final i = _comments.indexWhere((c) => c.id == commentId);
      if (i == -1) return;
      final c = _comments[i];
      c.isLiked = !c.isLiked;
      c.likes += c.isLiked ? 1 : -1;
    }

    if (idx != -1) {
      flip();
      notifyListeners();
    }
    final service = _service;
    if (service is ApiNewsService) {
      service.likeCommentAsync(commentId).then((result) {
        if (result.ok) return;
        if (idx != -1) flip();
        if (result.needsSignIn) {
          _promptSignInForComments();
          return;
        }
        _setCommentStatus(result.userMessage, isError: true);
        notifyListeners();
      });
    }
  }

  /// Deletes a comment the reader is allowed to remove ([ArticleComment.canDelete]).
  Future<void> deleteComment(String commentId) async {
    final service = _service;
    if (service is! ApiNewsService) {
      _comments = _comments.where((c) => c.id != commentId).toList();
      notifyListeners();
      return;
    }
    if (!isAuthenticated) {
      _promptSignInForComments();
      return;
    }
    final result = await service.deleteCommentAsync(commentId);
    if (result.ok) {
      _comments = _comments.where((c) => c.id != commentId).toList();
      _setCommentStatus('Comment deleted.');
    } else if (result.needsSignIn) {
      _promptSignInForComments();
      return;
    } else {
      _setCommentStatus(result.userMessage, isError: true);
    }
    notifyListeners();
  }

  /// Reports another reader's comment. [reason] is `spam`, `abuse` or `other`.
  Future<void> reportComment(String commentId, {String reason = 'other'}) async {
    final service = _service;
    if (service is! ApiNewsService) {
      _setCommentStatus('Thanks, our moderators will review this comment.');
      notifyListeners();
      return;
    }
    if (!isAuthenticated) {
      _promptSignInForComments();
      return;
    }
    final result = await service.reportCommentAsync(commentId, reason: reason);
    if (result.ok) {
      if (result.data == true) {
        _comments = _comments.where((c) => c.id != commentId).toList();
      }
      _setCommentStatus(result.message ?? 'Thanks, our moderators will review this comment.');
    } else if (result.needsSignIn) {
      _promptSignInForComments();
      return;
    } else {
      _setCommentStatus(result.userMessage, isError: true);
    }
    notifyListeners();
  }

  // ==========================================
  // MODALS & OVERLAYS STATE
  // ==========================================
  bool _showFullCoverageModal = false;
  bool get showFullCoverageModal => _showFullCoverageModal;

  bool _showInterestsModal = false;
  bool get showInterestsModal => _showInterestsModal;

  bool _showNotificationsModal = false;
  bool get showNotificationsModal => _showNotificationsModal;

  bool _showEditionModal = false;
  bool get showEditionModal => _showEditionModal;

  String _selectedEdition = 'United States';
  String get selectedEdition => _selectedEdition;

  bool _hasUnreadNotifications = true;
  bool get hasUnreadNotifications => _hasUnreadNotifications;

  void openFullCoverage() {
    _closeActiveOverlays(keepFullCoverage: true);
    _showFullCoverageModal = true;
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).fetchClustersAsync().then((_) => notifyListeners());
    }
  }
  void openFullCoverageModal() => openFullCoverage();

  void closeFullCoverage() {
    _showFullCoverageModal = false;
    notifyListeners();
  }
  void closeFullCoverageModal() => closeFullCoverage();

  void openInterestsModal() {
    _closeActiveOverlays(keepInterests: true);
    _showInterestsModal = true;
    notifyListeners();
  }

  void closeInterestsModal() {
    _showInterestsModal = false;
    notifyListeners();
  }

  /// Notification ids a guest has read on this device (guests have no
  /// server-side read state).
  final Set<String> _locallyReadNotificationIds = {};

  void toggleNotificationsModal() {
    final willOpen = !_showNotificationsModal;
    if (willOpen) {
      _closeActiveOverlays(keepNotifications: true);
      _showNotificationsModal = true;
      _hasUnreadNotifications = false;
    } else {
      _showNotificationsModal = false;
    }
    notifyListeners();
  }

  bool get hasAnyUnreadNotification => notifications.any((n) => !n.isRead);

  /// Marks one notification read: on the server for signed-in readers,
  /// locally for guests.
  void markNotificationRead(String id) {
    _locallyReadNotificationIds.add(id);
    final service = _service;
    if (service is ApiNewsService && isAuthenticated) {
      service.markNotificationReadAsync(id);
    }
    _refreshUnreadBadge();
    notifyListeners();
  }

  /// "Mark all read": POST /api/notifications {"all": true} for signed-in
  /// readers; guests keep local-only read state.
  void markAllNotificationsRead() {
    _locallyReadNotificationIds.addAll(notifications.map((n) => n.id));
    final service = _service;
    if (service is ApiNewsService && isAuthenticated) {
      service.markAllNotificationsReadAsync();
    }
    _hasUnreadNotifications = false;
    notifyListeners();
  }

  void closeNotificationsModal() {
    if (_showNotificationsModal) {
      _showNotificationsModal = false;
      notifyListeners();
    }
  }

  void openEditionModal() {
    _closeActiveOverlays(keepEdition: true);
    _showEditionModal = true;
    notifyListeners();
  }

  void closeEditionModal() {
    _showEditionModal = false;
    notifyListeners();
  }

  void setEdition(String edition) {
    _selectedEdition = edition;
    _showEditionModal = false;
    notifyListeners();
    if (_service is ApiNewsService) {
      final api = _service;
      api.updatePreferencesAsync(locationCountry: edition);
      api.fetchForYouAsync(topics: _userInterests, city: _selectedCity, country: edition).then((_) => notifyListeners());
    }
  }
  void setSelectedEdition(String edition) => setEdition(edition);

  // ==========================================
  // STICKY BOTTOM AUDIO BRIEFING
  // ==========================================
  static const int _briefingDurationSeconds = 300;
  bool _showBottomBriefing = true;
  bool get showBottomBriefing => _showBottomBriefing;

  bool _isBriefingPlaying = false;
  bool get isBriefingPlaying => _isBriefingPlaying;

  int _briefingElapsedSeconds = 0;
  double get briefingProgress => (_briefingElapsedSeconds / _briefingDurationSeconds).clamp(0.0, 1.0);
  String get briefingElapsedFormatted => _formatDurationSeconds(_briefingElapsedSeconds);
  String get briefingTotalFormatted => _formatDurationSeconds(_briefingDurationSeconds);

  String _formatDurationSeconds(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _startBriefingTimer() {
    _stopBriefingTimer();
    _briefingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isBriefingPlaying) {
        _stopBriefingTimer();
        return;
      }
      if (_briefingElapsedSeconds < _briefingDurationSeconds) {
        _briefingElapsedSeconds += 1;
      } else {
        _isBriefingPlaying = false;
        _briefingElapsedSeconds = 0;
        _stopBriefingTimer();
      }
      notifyListeners();
    });
  }

  void _stopBriefingTimer() {
    _briefingTimer?.cancel();
    _briefingTimer = null;
  }

  void toggleBottomBriefing() {
    _showBottomBriefing = true;
    _isBriefingPlaying = !_isBriefingPlaying;
    if (_isBriefingPlaying) {
      _startBriefingTimer();
    } else {
      _stopBriefingTimer();
    }
    notifyListeners();
  }
  void toggleBriefingPlaying() => toggleBottomBriefing();

  void closeBottomBriefing() {
    _showBottomBriefing = false;
    _isBriefingPlaying = false;
    _stopBriefingTimer();
    notifyListeners();
  }

  bool _isDisposed = false;

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopAudioTimer();
    _stopBriefingTimer();
    super.dispose();
  }

  void closeReaderModal() => closeArticleReader();
  void increaseReaderFontSize() => adjustReaderFontSize(2.0);
  void decreaseReaderFontSize() => adjustReaderFontSize(-2.0);
  void toggleAudioPlaying() => toggleArticleAudio();

  String _newCommentDraft = '';
  String get newCommentDraft => _newCommentDraft;
  void setNewCommentDraft(String text) {
    _newCommentDraft = text;
  }
  void postComment() {
    final draft = _newCommentDraft.trim();
    if (draft.isNotEmpty) {
      _newCommentDraft = '';
      addComment(draft);
    }
  }

  // ==========================================
  // THEME
  // ==========================================
  // Saved choice, else the device's light/dark setting (dark off the web).
  bool _isDarkMode = readThemePreference() ?? true;
  bool get isDarkMode => _isDarkMode;

  void toggleDarkMode() {
    _isDarkMode = !_isDarkMode;
    writeThemePreference(_isDarkMode);
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(
        preferences: _currentUser!.preferences.copyWith(darkMode: _isDarkMode),
      );
    }
    notifyListeners();
    if (_service is ApiNewsService) {
      (_service).updatePreferencesAsync(darkMode: _isDarkMode);
    }
  }

  // ==========================================
  // COMPUTED / FILTERED DOMAIN GETTERS
  // ==========================================
  /// Real weather for the selected city, or null while loading / unavailable
  /// (see [weatherState]). Never a made-up default.
  WeatherSnapshot? get currentWeather => _service.getWeather(_selectedCity);

  WidgetLoadState get weatherState {
    final service = _service;
    if (service is ApiNewsService) return service.weatherStateFor(_selectedCity);
    return currentWeather == null ? WidgetLoadState.unavailable : WidgetLoadState.ready;
  }

  /// e.g. "Weather: Open-Meteo" (or a sample-data label in sample mode).
  String? get weatherAttribution {
    final service = _service;
    if (service is ApiNewsService) return service.weatherAttributionFor(_selectedCity)?.label;
    return service is MockNewsService ? 'Sample weather — not real data' : null;
  }

  List<MarketTickerItem> get marketTickers => _service.getMarketTickers(sector: _selectedMarketSector);

  /// All-sector quotes (utility ribbon / sidebar), independent of the
  /// Markets screen's sector filter.
  List<MarketTickerItem> get allMarketTickers => _service.getMarketTickers(sector: 'All');

  WidgetLoadState marketsStateFor(String? sector) {
    final service = _service;
    if (service is ApiNewsService) return service.marketsStateFor(sector);
    return WidgetLoadState.ready;
  }

  WidgetLoadState get marketsState => marketsStateFor(_selectedMarketSector);

  /// e.g. "Market data: CoinGecko, Frankfurter · delayed".
  String? marketsAttributionFor(String? sector) {
    final service = _service;
    if (service is ApiNewsService) return service.marketsAttributionFor(sector)?.label;
    return service is MockNewsService ? 'Sample prices — not real market data' : null;
  }

  String? get marketsAttribution => marketsAttributionFor(_selectedMarketSector);

  /// Trending topics drawn from real stories; may be empty (hide the section).
  List<String> get trendingTags => _service.getTrendingTags();

  List<AppNotification> get notifications => _service
      .getNotifications()
      .map((n) => !n.isRead && _locallyReadNotificationIds.contains(n.id) ? n.copyWith(isRead: true) : n)
      .toList();

  /// Null when no real story cluster is available.
  StoryCluster? get fullCoverageCluster => _service.getFullCoverageCluster();
  List<TimelineEvent> get clusterTimeline => _service.getClusterTimeline();
  List<String> get availableInterests => _service.getAvailableInterests();
  List<String> get allAvailableInterests => availableInterests;

  List<Article> _dedupeArticles(List<Article> items) {
    final seenIds = <String>{};
    final seenTitles = <String>{};
    final result = <Article>[];
    for (final a in items) {
      final normTitle = a.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
      if (seenIds.add(a.id) && (normTitle.isEmpty || seenTitles.add(normTitle))) {
        result.add(a);
      }
    }
    return result;
  }

  List<NewsCategory> get categories => _service.getCategories();
  List<Article> get sampleArticles => _dedupeArticles(_service.getArticles());
  List<Article> get filteredArticles => headlinesArticles;
  List<Article> get breakingArticles => _dedupeArticles(_service.getBreakingArticles());
  List<Article> get trendingArticles => _dedupeArticles(_service.getTrendingArticles());

  List<Article> get headlinesArticles {
    return _dedupeArticles(_service.getArticles(category: _selectedCategory));
  }

  List<Article> get personalizedArticles {
    return _dedupeArticles(_service.getForYouArticles(interests: _userInterests));
  }

  List<Article> get localArticles {
    return _dedupeArticles(_service.getLocalArticles(city: _selectedCity));
  }

  List<Article> get marketArticles {
    final all = _dedupeArticles(_service.getArticles());
    return all.where((a) => a.category == 'business' || a.category == 'tech').toList();
  }

  List<Article> relatedArticlesFor(Article article, {int limit = 3}) {
    final all = _dedupeArticles(_service.getArticles());
    final sameCategory = all.where((a) => a.id != article.id && a.category == article.category).toList();
    final others = all.where((a) => a.id != article.id && a.category != article.category).toList();
    return [...sameCategory, ...others].take(limit).toList();
  }

  List<Article> get libraryArticles {
    final ids = _libraryTab == 'bookmarks'
        ? _bookmarkedIds
        : _libraryTab == 'read_later'
            ? _readLaterIds
            : _readingHistoryIds;
    final all = _service.getArticles();
    final map = <String, Article>{for (final a in all) a.id: a};
    if (_service is ApiNewsService) {
      final api = _service;
      for (final id in ids) {
        final cached = api.getCachedArticleById(id);
        if (cached != null) map[id] = cached;
      }
    }
    return _dedupeArticles(ids.map((id) => map[id]).whereType<Article>().toList());
  }

  int get totalQueueReadingMinutes {
    return libraryArticles.fold<int>(0, (sum, a) => sum + a.readTimeMinutes);
  }

  List<Article> get exploreArticles {
    return _dedupeArticles(_service.getArticles(
      query: _searchQuery,
      source: _selectedSourceFilter,
      sortBy: _sortBy,
    ));
  }
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:news_models/news_models.dart';
import '../../core/config/app_config.dart';
import '../mock/mock_data.dart';
import 'token_storage_service.dart';

/// Paginated response envelope returned by `/api/news` and `/api/news/search`.
class PaginatedArticlesResult {
  final List<Article> articles;
  final int total;
  final bool hasMore;

  const PaginatedArticlesResult({
    required this.articles,
    required this.total,
    required this.hasMore,
  });
}

/// Live weather plus its provenance, from `GET /api/widgets/weather`.
class WeatherReport {
  final WeatherSnapshot weather;
  final String source;
  final String? attributionUrl;
  final DateTime? asOf;

  /// True when this is fictional sample weather (debug/demo sample mode only).
  final bool isSample;

  const WeatherReport({
    required this.weather,
    required this.source,
    this.attributionUrl,
    this.asOf,
    this.isSample = false,
  });
}

/// Market quotes plus provenance, from `GET /api/widgets/markets`.
class MarketsReport {
  final List<MarketTickerItem> markets;
  final List<String> sources;
  final bool delayed;
  final DateTime? asOf;

  /// True when these are fictional sample prices (debug/demo sample mode only).
  final bool isSample;

  const MarketsReport({
    required this.markets,
    this.sources = const [],
    this.delayed = true,
    this.asOf,
    this.isSample = false,
  });
}

/// Outcome of a write call (comments, reports, ads) with the HTTP status so
/// the UI can react to 401 (sign in), 422 (spam filter) and 429 (rate limit).
class ApiResult<T> {
  final T? value;
  final int? statusCode;
  final String? error;
  final String? message;
  final Map<String, dynamic> data;

  const ApiResult({
    this.value,
    this.statusCode,
    this.error,
    this.message,
    this.data = const {},
  });

  bool get ok => statusCode != null && statusCode! >= 200 && statusCode! < 300;
  bool get needsSignIn => statusCode == 401;
  bool get isNetworkError => statusCode == null;

  /// Reader-facing explanation for a failed write.
  String get userMessage {
    if (statusCode == 429) {
      return "You're commenting too fast. Try again in a minute.";
    }
    if (statusCode == 401) return 'Please sign in to continue.';
    if (error != null && error!.trim().isNotEmpty) return error!;
    if (statusCode == null) {
      return "Couldn't reach ReadMore. Check your connection and try again.";
    }
    return 'Something went wrong. Please try again.';
  }
}

/// Abstract News Repository contract supporting live Dart Frog backend and mock offline testing.
abstract class NewsRepository {
  bool get isBackendConnected;

  /// Whether this build may show the fictional sample catalog when offline.
  bool get useSampleData;

  /// True while the caches still hold fictional sample content (sample mode
  /// and no successful backend response yet). The UI must label it.
  bool get isShowingSampleData;

  /// Whether the most recent [syncAllAsync] got any answer from the backend.
  bool get lastSyncReachedBackend;
  String? get authToken;
  bool get wasExplicitlySignedOut;
  Future<void> setAuthToken(String? token);
  Future<void> markSignedOut();

  List<Article> getCachedArticles({String? category, String? city, String? query});
  Article? getCachedArticleById(String id);

  Future<void> syncAllAsync({String city = 'New York', Set<String>? interests});
  Future<PaginatedArticlesResult> fetchArticlesAsync({
    String? category,
    String? query,
    String? source,
    String? sortBy,
    int limit = 30,
    int offset = 0,
  });
  Future<Article?> fetchArticleByIdAsync(String id);
  Future<List<Article>> fetchForYouAsync({
    Set<String>? topics,
    String? city,
    String? country,
    int limit = 20,
  });
  Future<List<Article>> fetchLocalNewsAsync({
    String? city,
    String? country,
    int limit = 15,
  });
  Future<List<Article>> fetchBreakingAsync();
  Future<List<Article>> fetchTrendingArticlesAsync({int limit = 10});
  Future<int> refreshFeedsAsync();

  Future<List<StoryCluster>> fetchClustersAsync();
  Future<StoryCluster?> fetchClusterByIdAsync(String id);
  Future<List<NewsCategory>> fetchCategoriesAsync();

  /// Real weather, or `null` when unavailable (never invented outside sample mode).
  Future<WeatherReport?> fetchWeatherAsync(String city);

  /// Real quotes, or `null` when unavailable (never invented outside sample mode).
  Future<MarketsReport?> fetchMarketTickersAsync({String? sector});
  Future<List<String>> fetchTrendingTagsAsync();
  Future<List<AppNotification>> fetchNotificationsAsync();
  Future<bool> markNotificationReadAsync(String id);

  /// Marks every notification read for the signed-in reader (`{"all": true}`).
  Future<bool> markAllNotificationsReadAsync();

  Future<List<ArticleComment>> fetchCommentsAsync(String articleId);
  Future<ApiResult<ArticleComment>> postCommentAsync(
    String articleId, {
    required String author,
    required String avatarUrl,
    required String text,
  });
  Future<ApiResult<bool>> toggleCommentLikeAsync(String commentId);

  /// `DELETE /api/comments?id=<commentId>`.
  Future<ApiResult<void>> deleteCommentAsync(String commentId);

  /// `POST /api/comments/report`; `value` is the server's `hidden` flag.
  Future<ApiResult<bool>> reportCommentAsync(String commentId, String reason);

  Future<List<SponsoredAd>> fetchSponsoredAdsAsync({
    String? placement,
    String? category,
  });
  /// `POST /api/ads`; `value` is the server's status (`active`/`pending_review`).
  Future<ApiResult<String>> createAdCampaignAsync(SponsoredAd ad);
  Future<void> recordAdClickAsync(String adId);

  Future<User?> fetchCurrentUserAsync();
  Future<Map<String, dynamic>> loginAsync(String email, String password);
  Future<Map<String, dynamic>> loginWithGoogleAsync({
    String? idToken,
    String? email,
    String? displayName,
    String? avatarUrl,
  });
  Future<Map<String, dynamic>> registerAsync(
    String email,
    String password,
    String displayName,
  );
  Future<Map<String, dynamic>> requestPasswordResetAsync(String email);
  Future<Map<String, dynamic>> resetPasswordAsync({
    required String email,
    required String token,
    required String newPassword,
  });
  Future<Map<String, dynamic>> changePasswordAsync({
    required String currentPassword,
    required String newPassword,
  });

  Future<List<Article>> fetchBookmarksAsync();
  Future<bool> saveBookmarkAsync(String articleId);
  Future<bool> removeBookmarkAsync(String articleId);
  Future<List<Article>> fetchReadLaterAsync();
  Future<bool> saveReadLaterAsync(String articleId);
  Future<bool> removeReadLaterAsync(String articleId);
  Future<User?> recordInteractionAsync(
    String articleId,
    String type, {
    int? dwellTimeSeconds,
  });
  Future<User?> updatePreferencesAsync({
    String? displayName,
    List<String>? followedTopics,
    String? locationCity,
    String? locationCountry,
    bool? audioAutoplay,
    bool? enableBreakingAlerts,
    bool? enableDailyBriefing,
    bool? darkMode,
  });
  Future<User?> upgradeSubscriptionAsync({
    String plan = 'annual',
    String paymentMethod = 'Google Pay',
  });
  Future<User?> cancelSubscriptionAsync();
  Future<User?> toggleAdFreeAsync();

  List<NewsCategory> getFallbackCategories();
  MarketsReport? getCachedMarkets();
  WeatherReport? getCachedWeather(String city);
  List<String> getFallbackTrendingTags();
  List<AppNotification> getFallbackNotifications();
  List<SponsoredAd> getFallbackAds();
  StoryCluster? getFallbackCluster();
  List<TimelineEvent> getFallbackTimeline();
}

/// Live HTTP implementation talking to ReadMore's Dart Frog API with resilient cache fallback.
class ApiNewsRepository implements NewsRepository {
  final String baseUrl;
  final http.Client _client;
  final TokenStorageService _storage;

  @override
  final bool useSampleData;

  final Map<String, Article> _articlesById = {};
  List<Article> _cachedArticles = const [];
  final Map<String, List<Article>> _cachedLocalByCity = {};
  List<Article> _cachedForYou = const [];
  List<NewsCategory> _cachedCategories = List.of(NewsCategory.allCategories);
  final Map<String, WeatherReport> _weatherByCity = {};
  MarketsReport? _cachedMarkets;
  List<String> _cachedTags = const [];
  List<AppNotification> _cachedNotifications = const [];
  final Map<String, List<ArticleComment>> _commentsByArticle = {};
  List<SponsoredAd> _cachedAds = const [];
  List<StoryCluster> _cachedClusters = const [];

  bool _isBackendConnected = false;
  bool _servingSample = false;
  bool _reachedDuringSync = false;
  bool _lastSyncReachedBackend = false;
  String? _authToken;

  ApiNewsRepository({
    String? baseUrl,
    http.Client? client,
    TokenStorageService? storage,
    bool? useSampleData,
  })  : baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _client = client ?? http.Client(),
        _storage = storage ?? TokenStorageService(),
        useSampleData = useSampleData ?? AppConfig.useSampleData {
    _authToken = _storage.getToken();
    if (this.useSampleData) _seedSampleData();
  }

  /// Loads the fictional sample catalog (debug/demo sample mode only).
  void _seedSampleData() {
    _servingSample = true;
    _cachedArticles = List.of(MobileMockData.sampleArticles);
    _mergeArticles(_cachedArticles);
    _mergeArticles(MobileMockData.fullCoverageCluster.alternativePerspectives);
    _cachedClusters = [MobileMockData.fullCoverageCluster];
    _cachedTags = List.of(MobileMockData.trendingTags);
    _cachedNotifications = List.of(MobileMockData.notifications);
    _cachedAds = List.of(MobileMockData.initialAds);
    _cachedMarkets = const MarketsReport(
      markets: MobileMockData.marketTicker,
      sources: ['Sample data'],
      delayed: false,
      isSample: true,
    );
    MobileMockData.cityWeatherMap.forEach((city, w) {
      _weatherByCity[city] = WeatherReport(
        weather: w,
        source: 'Sample data',
        isSample: true,
      );
    });
    _commentsByArticle['seed-top-1'] = List.of(MobileMockData.initialComments);
  }

  /// Called on every successful backend response. The first one drops all
  /// sample content so it can never mix with real stories.
  void _markConnected() {
    _isBackendConnected = true;
    _reachedDuringSync = true;
    if (!_servingSample) return;
    _servingSample = false;
    _articlesById.clear();
    _cachedArticles = const [];
    _cachedLocalByCity.clear();
    _cachedForYou = const [];
    _weatherByCity.clear();
    _cachedMarkets = null;
    _cachedTags = const [];
    _cachedNotifications = const [];
    _commentsByArticle.clear();
    _cachedAds = const [];
    _cachedClusters = const [];
  }

  @override
  bool get isBackendConnected => _isBackendConnected;

  @override
  bool get isShowingSampleData => _servingSample;

  @override
  bool get lastSyncReachedBackend => _lastSyncReachedBackend;

  @override
  String? get authToken => _authToken;

  @override
  bool get wasExplicitlySignedOut => _storage.wasExplicitlySignedOut;

  @override
  Future<void> setAuthToken(String? token) async {
    _authToken = token;
    await _storage.saveToken(token);
  }

  @override
  Future<void> markSignedOut() async {
    _authToken = null;
    _cachedForYou = const [];
    await _storage.markSignedOut();
  }

  Map<String, String> _headers({bool jsonContent = true}) {
    final headers = <String, String>{};
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    if (_authToken != null && _authToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  void _mergeArticles(List<Article> items) {
    for (final a in items) {
      _articlesById[a.id] = a;
    }
  }

  @override
  Article? getCachedArticleById(String id) => _articlesById[id];

  @override
  List<Article> getCachedArticles({
    String? category,
    String? city,
    String? query,
  }) {
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      return _cachedArticles
          .where((a) =>
              a.title.toLowerCase().contains(q) ||
              a.summary.toLowerCase().contains(q) ||
              a.category.toLowerCase().contains(q) ||
              a.source.name.toLowerCase().contains(q) ||
              a.tags.any((t) => t.toLowerCase().contains(q)))
          .toList();
    }
    if (city != null && city.isNotEmpty) {
      final cached = _cachedLocalByCity[city];
      if (cached != null && cached.isNotEmpty) return cached;
      return _cachedArticles
          .where((a) => (a.city ?? '').toLowerCase() == city.toLowerCase())
          .toList();
    }
    if (category != null &&
        category.isNotEmpty &&
        category.toLowerCase() != 'top') {
      if (category.toLowerCase() == 'for_you' ||
          category.toLowerCase() == 'for-you') {
        return _cachedForYou.isNotEmpty ? _cachedForYou : _cachedArticles;
      }
      return _cachedArticles
          .where((a) => a.category.toLowerCase() == category.toLowerCase())
          .toList();
    }
    return _cachedArticles;
  }

  @override
  Future<void> syncAllAsync({
    String city = 'New York',
    Set<String>? interests,
  }) async {
    _reachedDuringSync = false;
    try {
      await _syncAll(city: city, interests: interests);
    } finally {
      _lastSyncReachedBackend = _reachedDuringSync;
    }
  }

  Future<void> _syncAll({required String city, Set<String>? interests}) async {
    await Future.wait([
      fetchArticlesAsync(),
      fetchCategoriesAsync(),
      fetchWeatherAsync(city),
      fetchMarketTickersAsync(),
      fetchTrendingTagsAsync(),
      fetchNotificationsAsync(),
      fetchSponsoredAdsAsync(),
      fetchClustersAsync(),
      fetchForYouAsync(topics: interests, city: city),
      fetchLocalNewsAsync(city: city),
    ]);
  }

  @override
  Future<PaginatedArticlesResult> fetchArticlesAsync({
    String? category,
    String? query,
    String? source,
    String? sortBy,
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final hasQuery = query != null && query.trim().isNotEmpty;
      final endpoint = hasQuery ? '/news/search' : '/news';
      final params = <String, String>{
        'limit': '$limit',
        'offset': '$offset',
        if (hasQuery) 'q': query.trim(),
        if (category != null && category.isNotEmpty) 'category': category,
        if (source != null && source.isNotEmpty) 'source': source,
        if (sortBy != null && sortBy.isNotEmpty) 'sortBy': sortBy,
      };
      final uri = Uri.parse('$baseUrl$endpoint').replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['articles'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _markConnected();
        _mergeArticles(parsed);
        if (!hasQuery &&
            (category == null || category == 'top') &&
            offset == 0 &&
            parsed.isNotEmpty) {
          _cachedArticles = parsed;
        }
        return PaginatedArticlesResult(
          articles: parsed,
          total: (data['total'] as num?)?.toInt() ?? parsed.length,
          hasMore: data['hasMore'] as bool? ?? false,
        );
      }
    } catch (_) {}

    final fallback = getCachedArticles(category: category, query: query);
    return PaginatedArticlesResult(
      articles: fallback,
      total: fallback.length,
      hasMore: false,
    );
  }

  @override
  Future<Article?> fetchArticleByIdAsync(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/news/${Uri.encodeComponent(id)}');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['article'] as Map<String, dynamic>?;
        if (raw != null) {
          final article = Article.fromJson(raw);
          _markConnected();
          _articlesById[article.id] = article;
          return article;
        }
      }
    } catch (_) {}
    return _articlesById[id];
  }

  @override
  Future<List<Article>> fetchForYouAsync({
    Set<String>? topics,
    String? city,
    String? country,
    int limit = 20,
  }) async {
    try {
      final params = <String, String>{
        'limit': '$limit',
        if (topics != null && topics.isNotEmpty) 'topics': topics.join(','),
        if (city != null && city.isNotEmpty) 'city': city,
        if (country != null && country.isNotEmpty) 'country': country,
      };
      final uri =
          Uri.parse('$baseUrl/news/for_you').replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['articles'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _markConnected();
        _mergeArticles(parsed);
        _cachedForYou = parsed;
        return parsed;
      }
    } catch (_) {}
    return _cachedForYou.isNotEmpty ? _cachedForYou : _cachedArticles;
  }

  @override
  Future<List<Article>> fetchLocalNewsAsync({
    String? city,
    String? country,
    int limit = 15,
  }) async {
    try {
      final params = <String, String>{
        'limit': '$limit',
        if (city != null && city.isNotEmpty) 'city': city,
        if (country != null && country.isNotEmpty) 'country': country,
      };
      final uri =
          Uri.parse('$baseUrl/news/local').replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['articles'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _markConnected();
        _mergeArticles(parsed);
        if (city != null && city.isNotEmpty) {
          _cachedLocalByCity[city] = parsed;
        }
        return parsed;
      }
    } catch (_) {}
    return getCachedArticles(city: city);
  }

  @override
  Future<List<Article>> fetchBreakingAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/news/breaking');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['articles'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _markConnected();
        _mergeArticles(parsed);
        return parsed;
      }
    } catch (_) {}
    return _cachedArticles.where((a) => a.isBreaking).toList();
  }

  @override
  Future<List<Article>> fetchTrendingArticlesAsync({int limit = 10}) async {
    try {
      final uri = Uri.parse('$baseUrl/news/trending?limit=$limit');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['articles'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _markConnected();
        _mergeArticles(parsed);
        return parsed;
      }
    } catch (_) {}
    return _cachedArticles.take(limit).toList();
  }

  @override
  Future<int> refreshFeedsAsync() async {
    // The backend polls publishers itself every 15 minutes; forcing a poll is
    // admin-only, so pull-to-refresh just re-syncs ingested stories.
    try {
      await syncAllAsync();
    } catch (_) {}
    return 0;
  }

  @override
  Future<List<StoryCluster>> fetchClustersAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/news/clusters');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['clusters'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => StoryCluster.fromJson(e as Map<String, dynamic>))
            .toList();
        _markConnected();
        _cachedClusters = parsed;
        for (final c in parsed) {
          _articlesById[c.primaryArticle.id] = c.primaryArticle;
          _mergeArticles(c.alternativePerspectives);
        }
        return _cachedClusters;
      }
    } catch (_) {}
    return _cachedClusters;
  }

  @override
  Future<StoryCluster?> fetchClusterByIdAsync(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/news/clusters/${Uri.encodeComponent(id)}');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['cluster'] as Map<String, dynamic>?;
        if (raw != null) return StoryCluster.fromJson(raw);
      }
    } catch (_) {}
    return _cachedClusters.isNotEmpty ? _cachedClusters.first : null;
  }

  @override
  Future<List<NewsCategory>> fetchCategoriesAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/categories');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['categories'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => NewsCategory.fromJson(e as Map<String, dynamic>))
            .toList();
        if (parsed.isNotEmpty) {
          _cachedCategories = parsed;
        }
        return _cachedCategories;
      }
    } catch (_) {}
    return _cachedCategories;
  }

  static DateTime? _parseAsOf(Object? raw) =>
      raw is String ? DateTime.tryParse(raw) : null;

  @override
  Future<WeatherReport?> fetchWeatherAsync(String city) async {
    try {
      final uri = Uri.parse('$baseUrl/widgets/weather')
          .replace(queryParameters: {'city': city});
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['weather'];
        if (raw is Map<String, dynamic>) {
          final report = WeatherReport(
            weather: WeatherSnapshot.fromJson(raw),
            source: (data['source'] as String?)?.trim().isNotEmpty == true
                ? data['source'] as String
                : 'Open-Meteo',
            attributionUrl: data['attributionUrl'] as String?,
            asOf: _parseAsOf(data['asOf']),
          );
          _weatherByCity[city] = report;
          return report;
        }
        _weatherByCity.remove(city);
        return null;
      }
      if (resp.statusCode == 503) {
        // Provider down: never substitute invented weather.
        _markConnected();
        _weatherByCity.remove(city);
        return null;
      }
    } catch (_) {}
    // Offline: keep the last real reading for this city (or sample-mode weather).
    return _weatherByCity[city];
  }

  @override
  Future<MarketsReport?> fetchMarketTickersAsync({String? sector}) async {
    final isAll = sector == null || sector.isEmpty || sector == 'All';
    try {
      final params = <String, String>{
        if (!isAll) 'sector': sector,
      };
      final uri =
          Uri.parse('$baseUrl/widgets/markets').replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['markets'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => MarketTickerItem.fromJson(e as Map<String, dynamic>))
            .toList();
        final report = MarketsReport(
          markets: parsed,
          sources: (data['sources'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
          delayed: data['delayed'] as bool? ?? true,
          asOf: _parseAsOf(data['asOf']),
        );
        if (isAll) _cachedMarkets = report;
        return report;
      }
    } catch (_) {}
    final cached = _cachedMarkets;
    if (cached == null) return null;
    if (isAll) return cached;
    return MarketsReport(
      markets: cached.markets
          .where((m) => m.sector.toLowerCase() == sector.toLowerCase())
          .toList(),
      sources: cached.sources,
      delayed: cached.delayed,
      asOf: cached.asOf,
      isSample: cached.isSample,
    );
  }

  @override
  Future<List<String>> fetchTrendingTagsAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/widgets/trending');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['trendingTopics'] as List<dynamic>? ?? const [];
        // May legitimately be empty; the UI hides the section then.
        _cachedTags = raw.map((e) => e.toString()).toList();
        return _cachedTags;
      }
    } catch (_) {}
    return _cachedTags;
  }

  @override
  Future<List<AppNotification>> fetchNotificationsAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['notifications'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
            .toList();
        _cachedNotifications = parsed;
        return parsed;
      }
    } catch (_) {}
    return _cachedNotifications;
  }

  @override
  Future<bool> markNotificationReadAsync(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final resp = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'id': id}))
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> markAllNotificationsReadAsync() async {
    if (_authToken == null || _authToken!.isEmpty) return false;
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final resp = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'all': true}))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        _cachedNotifications = _cachedNotifications
            .map((n) => n.copyWith(isRead: true))
            .toList();
        return true;
      }
    } catch (_) {}
    return false;
  }

  @override
  Future<List<ArticleComment>> fetchCommentsAsync(String articleId) async {
    try {
      final uri =
          Uri.parse('$baseUrl/news/${Uri.encodeComponent(articleId)}/comments');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['comments'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => ArticleComment.fromJson(e as Map<String, dynamic>))
            .toList();
        _commentsByArticle[articleId] = parsed;
        return parsed;
      }
    } catch (_) {}
    return _commentsByArticle[articleId] ?? const [];
  }

  static Map<String, dynamic> _decodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {};
  }

  ApiResult<T> _resultFrom<T>(http.Response resp, {T? value}) {
    final data = _decodeMap(resp.body);
    return ApiResult<T>(
      value: value,
      statusCode: resp.statusCode,
      error: data['error'] as String?,
      message: data['message'] as String?,
      data: data,
    );
  }

  @override
  Future<ApiResult<ArticleComment>> postCommentAsync(
    String articleId, {
    required String author,
    required String avatarUrl,
    required String text,
  }) async {
    try {
      final uri =
          Uri.parse('$baseUrl/news/${Uri.encodeComponent(articleId)}/comments');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'author': author,
              'avatarUrl': avatarUrl,
              'text': text,
            }),
          )
          .timeout(const Duration(seconds: 6));
      final data = _decodeMap(resp.body);
      ArticleComment? created;
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final raw = data['comment'];
        if (raw is Map<String, dynamic>) {
          // The author can always delete what they just wrote.
          created = ArticleComment.fromJson(raw);
          if (!raw.containsKey('canDelete')) created.canDelete = true;
        }
      }
      return _resultFrom<ArticleComment>(resp, value: created);
    } catch (_) {}
    return const ApiResult<ArticleComment>();
  }

  @override
  Future<ApiResult<bool>> toggleCommentLikeAsync(String commentId) async {
    try {
      final uri = Uri.parse('$baseUrl/comments/like');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'commentId': commentId}),
          )
          .timeout(const Duration(seconds: 5));
      final data = _decodeMap(resp.body);
      return _resultFrom<bool>(resp, value: data['isLiked'] as bool?);
    } catch (_) {}
    return const ApiResult<bool>();
  }

  @override
  Future<ApiResult<void>> deleteCommentAsync(String commentId) async {
    try {
      final uri = Uri.parse('$baseUrl/comments')
          .replace(queryParameters: {'id': commentId});
      final resp = await _client
          .delete(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        for (final list in _commentsByArticle.values) {
          list.removeWhere((c) => c.id == commentId);
        }
      }
      return _resultFrom<void>(resp);
    } catch (_) {}
    return const ApiResult<void>();
  }

  @override
  Future<ApiResult<bool>> reportCommentAsync(
    String commentId,
    String reason,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/comments/report');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'commentId': commentId, 'reason': reason}),
          )
          .timeout(const Duration(seconds: 5));
      final data = _decodeMap(resp.body);
      final hidden = data['hidden'] as bool? ?? false;
      if (resp.statusCode == 200 && hidden) {
        for (final list in _commentsByArticle.values) {
          list.removeWhere((c) => c.id == commentId);
        }
      }
      return _resultFrom<bool>(resp, value: hidden);
    } catch (_) {}
    return const ApiResult<bool>();
  }

  @override
  Future<List<SponsoredAd>> fetchSponsoredAdsAsync({
    String? placement,
    String? category,
  }) async {
    try {
      final params = <String, String>{
        'placement': ?placement,
        'category': ?category,
      };
      final uri = Uri.parse('$baseUrl/ads').replace(queryParameters: params);
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        _markConnected();
        final raw = data['ads'] as List<dynamic>? ?? const [];
        final parsed = raw
            .map((e) => SponsoredAd.fromJson(e as Map<String, dynamic>))
            .toList();
        if (placement == null && category == null) {
          _cachedAds = parsed;
        }
        return parsed;
      }
    } catch (_) {}
    return _cachedAds;
  }

  @override
  Future<ApiResult<String>> createAdCampaignAsync(SponsoredAd ad) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult<String>(
        statusCode: 401,
        error: 'Please sign in to submit a campaign.',
      );
    }
    try {
      final uri = Uri.parse('$baseUrl/ads');
      final resp = await _client
          .post(uri, headers: _headers(), body: jsonEncode(ad.toJson()))
          .timeout(const Duration(seconds: 6));
      final data = _decodeMap(resp.body);
      String? status = data['status'] as String?;
      final rawAd = data['ad'];
      if (status == null && rawAd is Map<String, dynamic>) {
        status = rawAd['status'] as String?;
      }
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        status ??= 'active';
      }
      return _resultFrom<String>(resp, value: status);
    } catch (_) {}
    return const ApiResult<String>();
  }

  @override
  Future<void> recordAdClickAsync(String adId) async {
    try {
      final uri = Uri.parse('$baseUrl/ads/click');
      await _client
          .post(uri, headers: _headers(), body: jsonEncode({'adId': adId}))
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  @override
  Future<User?> fetchCurrentUserAsync() async {
    if (_authToken == null || _authToken!.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/auth/me');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      } else if (resp.statusCode == 401) {
        await setAuthToken(null);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Map<String, dynamic>> loginAsync(String email, String password) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/login');
      final resp = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (resp.statusCode == 200 && data['token'] is String) {
        await setAuthToken(data['token'] as String);
        _markConnected();
      }
      return data;
    } catch (_) {
      return {'error': 'Unable to reach ReadMore server. Check your connection.'};
    }
  }

  @override
  Future<Map<String, dynamic>> loginWithGoogleAsync({
    String? idToken,
    String? email,
    String? displayName,
    String? avatarUrl,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/google');
      final body = <String, dynamic>{
        'idToken': ?idToken,
        'email': ?email,
        'displayName': ?displayName,
        'avatarUrl': ?avatarUrl,
      };
      final resp = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (resp.statusCode == 200 && data['token'] is String) {
        await setAuthToken(data['token'] as String);
        _markConnected();
      }
      return data;
    } catch (_) {
      return {'error': 'Google sign-in could not connect to the backend.'};
    }
  }

  @override
  Future<Map<String, dynamic>> registerAsync(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/register');
      final resp = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              'displayName': displayName,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if ((resp.statusCode == 200 || resp.statusCode == 201) &&
          data['token'] is String) {
        await setAuthToken(data['token'] as String);
        _markConnected();
      }
      return data;
    } catch (_) {
      return {'error': 'Registration failed due to network error.'};
    }
  }

  @override
  Future<Map<String, dynamic>> requestPasswordResetAsync(String email) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/forgot_password');
      final resp = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email}),
          )
          .timeout(const Duration(seconds: 6));
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Could not send reset code.'};
    }
  }

  @override
  Future<Map<String, dynamic>> resetPasswordAsync({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/reset_password');
      final resp = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'code': token, 'newPassword': newPassword}),
          )
          .timeout(const Duration(seconds: 15));
      return jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'Could not reset passphrase.'};
    }
  }

  @override
  Future<Map<String, dynamic>> changePasswordAsync({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/change_password');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      // Changing the password signs out other sessions and issues a new token.
      final newToken = data['token'];
      if (resp.statusCode == 200 && newToken is String) await setAuthToken(newToken);
      return data;
    } catch (_) {
      return {'error': 'Could not update passphrase.'};
    }
  }

  @override
  Future<List<Article>> fetchBookmarksAsync() async {
    if (_authToken == null) return const [];
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['bookmarks'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _mergeArticles(parsed);
        return parsed;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<bool> saveBookmarkAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'articleId': articleId}),
          )
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200 || resp.statusCode == 201;
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> removeBookmarkAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks')
          .replace(queryParameters: {'articleId': articleId});
      final resp = await _client
          .delete(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {}
    return false;
  }

  @override
  Future<List<Article>> fetchReadLaterAsync() async {
    if (_authToken == null) return const [];
    try {
      final uri = Uri.parse('$baseUrl/user/read_later');
      final resp = await _client
          .get(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['readLater'] as List<dynamic>? ?? const [];
        final parsed =
            raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _mergeArticles(parsed);
        return parsed;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<bool> saveReadLaterAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/read_later');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'articleId': articleId}),
          )
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200 || resp.statusCode == 201;
    } catch (_) {}
    return false;
  }

  @override
  Future<bool> removeReadLaterAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/read_later')
          .replace(queryParameters: {'articleId': articleId});
      final resp = await _client
          .delete(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {}
    return false;
  }

  @override
  Future<User?> recordInteractionAsync(
    String articleId,
    String type, {
    int? dwellTimeSeconds,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/user/interaction');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'articleId': articleId,
              'type': type,
              'dwellTimeSeconds': ?dwellTimeSeconds,
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<User?> updatePreferencesAsync({
    String? displayName,
    List<String>? followedTopics,
    String? locationCity,
    String? locationCountry,
    bool? audioAutoplay,
    bool? enableBreakingAlerts,
    bool? enableDailyBriefing,
    bool? darkMode,
  }) async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/preferences');
      final payload = <String, dynamic>{
        'displayName': ?displayName,
        'followedTopics': ?followedTopics,
        'locationCity': ?locationCity,
        'locationCountry': ?locationCountry,
        'audioAutoplay': ?audioAutoplay,
        'enableBreakingAlerts': ?enableBreakingAlerts,
        'enableDailyBriefing': ?enableDailyBriefing,
        'darkMode': ?darkMode,
      };
      final resp = await _client
          .put(uri, headers: _headers(), body: jsonEncode(payload))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<User?> upgradeSubscriptionAsync({
    String plan = 'annual',
    String paymentMethod = 'Google Pay',
  }) async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/subscription');
      final resp = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'plan': plan, 'paymentMethod': paymentMethod}),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<User?> cancelSubscriptionAsync() async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/subscription');
      final resp = await _client
          .delete(uri, headers: _headers(jsonContent: false))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<User?> toggleAdFreeAsync() async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/toggle_ad_free');
      final resp = await _client
          .post(uri, headers: _headers())
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final raw = data['user'] as Map<String, dynamic>?;
        if (raw != null) return User.fromJson(raw);
      }
    } catch (_) {}
    return null;
  }

  @override
  List<NewsCategory> getFallbackCategories() => _cachedCategories;

  @override
  MarketsReport? getCachedMarkets() => _cachedMarkets;

  @override
  WeatherReport? getCachedWeather(String city) => _weatherByCity[city];

  @override
  List<String> getFallbackTrendingTags() => _cachedTags;

  @override
  List<AppNotification> getFallbackNotifications() => _cachedNotifications;

  @override
  List<SponsoredAd> getFallbackAds() => _cachedAds;

  @override
  StoryCluster? getFallbackCluster() =>
      _cachedClusters.isNotEmpty ? _cachedClusters.first : null;

  @override
  List<TimelineEvent> getFallbackTimeline() {
    final cluster = getFallbackCluster();
    if (cluster != null && cluster.timeline.isNotEmpty) return cluster.timeline;
    return _servingSample ? MobileMockData.clusterTimeline : const [];
  }
}

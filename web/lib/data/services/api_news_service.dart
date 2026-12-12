import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:news_models/news_models.dart';
import '../../core/config/app_config.dart';
import 'google_oauth_helper.dart';
import 'news_service.dart';
import 'token_storage.dart';

/// Production-ready HTTP NewsService that connects to the Dart Frog backend
/// running at [baseUrl] (default http://localhost:8085/api).
///
/// - Provides synchronous cache access for instant, zero-latency FlartDart renders.
/// - Performs asynchronous live HTTP requests across all backend endpoints.
/// - Persists JWT auth tokens in browser storage (via conditional web/stub storage).
/// - Never invents content: when the backend is unreachable the caches stay
///   empty (or keep the real data already loaded) and [isOffline] turns true.
///   Only when [useSampleData] is on (debug/demo builds, see [kUseSampleData])
///   does it fall back to the fictional [MockNewsService] catalog, and then
///   [isShowingSampleData] is true so the UI can label it.
class ApiNewsService implements NewsService {
  static const String _tokenKey = 'readmore_jwt_token';
  static const String _signedOutKey = 'readmore_signed_out';

  final String baseUrl;
  final http.Client _client;
  final MockNewsService _fallback = MockNewsService();

  /// Whether the fictional sample catalog may be shown while the backend has
  /// not answered. Defaults to the build-time [kUseSampleData] switch.
  final bool useSampleData;

  /// True until the backend answers once (only ever true in sample mode).
  bool _sampleActive = false;
  bool get isShowingSampleData => _sampleActive;

  // In-memory caches for instant synchronous rendering
  final Map<String, Article> _articlesById = {};
  List<Article> _cachedArticles = [];
  final Map<String, List<Article>> _articlesByCategory = {};
  List<Article> _cachedForYouArticles = [];
  final Map<String, List<Article>> _cachedLocalByCity = {};
  List<Article> _cachedSearchArticles = [];
  String? _lastSearchQueryKey;
  List<Article> _cachedBreakingArticles = [];
  List<Article> _cachedTrendingArticles = [];
  List<NewsCategory> _cachedCategories = [];
  final Map<String, WeatherSnapshot> _cachedWeatherByCity = {};
  final Map<String, WeatherAttribution> _weatherAttributionByCity = {};
  final Set<String> _weatherUnavailable = {};
  final Set<String> _weatherLoading = {};
  List<MarketTickerItem> _cachedMarketTickers = [];
  final Map<String, List<MarketTickerItem>> _cachedMarketTickersBySector = {};
  final Map<String, MarketsAttribution> _marketsAttributionBySector = {};
  final Set<String> _marketsUnavailable = {};
  final Set<String> _marketsLoaded = {};
  List<String> _cachedTrendingTags = [];
  List<AppNotification> _cachedNotifications = [];
  final Map<String, List<ArticleComment>> _cachedCommentsByArticle = {};
  List<SponsoredAd> _cachedAds = [];
  List<StoryCluster> _cachedClusters = [];
  StoryCluster? _cachedCluster;
  List<TimelineEvent>? _cachedTimeline;

  // Backend connectivity & auth state
  bool _isBackendConnected = false;
  bool get isBackendConnected => _isBackendConnected;

  bool _isSyncing = false;
  bool _hasCompletedSync = false;
  bool _lastSyncFailed = false;
  int _backendResponses = 0;

  /// True while a full feed sync is in flight.
  bool get isSyncing => _isSyncing;

  /// True once at least one full sync attempt has finished.
  bool get hasCompletedSync => _hasCompletedSync;

  /// True when the most recent sync could not reach the backend at all.
  bool get isOffline => _lastSyncFailed;

  /// Records that the backend answered. The first answer discards every piece
  /// of fictional sample content so it can never mix with real stories.
  void _markConnected() {
    _isBackendConnected = true;
    _backendResponses++;
    _lastSyncFailed = false;
    if (_sampleActive) {
      _sampleActive = false;
      _clearSampleCaches();
    }
  }

  void _clearSampleCaches() {
    _articlesById.clear();
    _cachedArticles = [];
    _cachedMarketTickers = [];
    _cachedTrendingTags = [];
    _cachedNotifications = [];
    _cachedAds = [];
    _cachedCluster = null;
    _cachedTimeline = null;
    _cachedCommentsByArticle.clear();
  }

  String? _authToken;
  String? get authToken => _authToken;

  void setAuthToken(String? token) {
    _authToken = token;
    if (token != null && token.isNotEmpty) {
      writeStoredValue(_tokenKey, token);
      removeStoredValue(_signedOutKey);
    } else {
      removeStoredValue(_tokenKey);
    }
  }

  bool get wasExplicitlySignedOut => readStoredValue(_signedOutKey) == 'true';

  void markSignedOut() {
    _authToken = null;
    removeStoredValue(_tokenKey);
    writeStoredValue(_signedOutKey, 'true');
    _cachedForYouArticles = [];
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

  ApiNewsService({
    this.baseUrl = 'http://localhost:8085/api',
    http.Client? client,
    bool? useSampleData,
  })  : _client = client ?? http.Client(),
        useSampleData = useSampleData ?? kUseSampleData {
    _authToken = readStoredValue(_tokenKey);
    if (this.useSampleData) {
      _sampleActive = true;
      _initializeCachesFromFallback();
    }
  }

  void _initializeCachesFromFallback() {
    _cachedArticles = _fallback.getArticles();
    for (final a in _cachedArticles) {
      _articlesById[a.id] = a;
    }
    _cachedCategories = _fallback.getCategories();
    _cachedMarketTickers = _fallback.getMarketTickers();
    _cachedTrendingTags = _fallback.getTrendingTags();
    _cachedNotifications = _fallback.getNotifications();
    _cachedAds = _fallback.getSponsoredAds();
    _cachedCluster = _fallback.getFullCoverageCluster();
    _cachedTimeline = _fallback.getClusterTimeline();
  }

  void _mergeArticles(List<Article> items) {
    for (final item in items) {
      _articlesById[item.id] = item;
    }
  }

  Article? getCachedArticleById(String id) => _articlesById[id];

  // =========================================================================
  // SYNCHRONOUS CONTRACT (Implements NewsService)
  // =========================================================================

  @override
  List<Article> getArticles({String? category, String? city, String? query, String? source, String? sortBy}) {
    if (query != null && query.trim().isNotEmpty) {
      final qKey = '${query.trim().toLowerCase()}|${source ?? 'all'}|${sortBy ?? 'latest'}';
      if (_lastSearchQueryKey == qKey) {
        return _cachedSearchArticles;
      }
    }

    if (category != null && category != 'top' && category != 'all') {
      final catKey = '${category.toLowerCase()}|${source ?? 'all'}|${sortBy ?? 'latest'}';
      if (_articlesByCategory.containsKey(catKey) && _articlesByCategory[catKey]!.isNotEmpty) {
        return _articlesByCategory[catKey]!;
      }
    }

    var list = _cachedArticles.isNotEmpty
        ? _cachedArticles
        : (_sampleActive ? _fallback.getArticles() : const <Article>[]);

    if (category != null && category != 'top' && category != 'all') {
      list = list.where((a) => a.category.toLowerCase() == category.toLowerCase()).toList();
    }

    if (city != null && city.isNotEmpty) {
      final c = city.toLowerCase();
      final wordRegex = RegExp('\\b${RegExp.escape(c)}\\b', caseSensitive: false);
      list = list.where((a) {
        return (a.city?.toLowerCase() == c) ||
            a.tags.any((t) => t.toLowerCase() == c) ||
            wordRegex.hasMatch(a.title) ||
            wordRegex.hasMatch(a.summary);
      }).toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final cleaned = query.trim().replaceAll('#', '');
      final q = cleaned.toLowerCase();
      final qCompact = q.replaceAll(RegExp(r'[^a-z0-9]'), '');
      final tokens = cleaned
          .replaceAllMapped(RegExp(r'([A-Z]+)([A-Z][a-z])'), (m) => '${m.group(1)} ${m.group(2)}')
          .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m.group(1)} ${m.group(2)}')
          .replaceAllMapped(RegExp(r'([A-Za-z])(\d)'), (m) => '${m.group(1)} ${m.group(2)}')
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((t) => t.length >= 2)
          .toList();
      list = list.where((a) {
        final catTerms = _categorySearchTerms(a.category);
        final haystack =
            '${a.title} ${a.summary} $catTerms ${a.subcategory ?? ''} ${a.tags.join(' ')} ${a.source.name}'.toLowerCase();
        if (haystack.contains(q)) return true;
        if (qCompact.length >= 3 &&
            haystack.replaceAll(RegExp(r'[^a-z0-9]'), '').contains(qCompact)) {
          return true;
        }
        if (tokens.length > 1) {
          return tokens.every((tok) => haystack.contains(tok));
        }
        return false;
      }).toList();
    }

    if (source != null && source != 'all') {
      list = list.where((a) => a.source.slug == source).toList();
    }

    if (sortBy == 'most_read' || sortBy == 'popular') {
      list = List.from(list)..sort((a, b) => b.likeCount.compareTo(a.likeCount));
    }

    return list;
  }

  static String _categorySearchTerms(String category) {
    switch (category.toLowerCase()) {
      case 'tech':
        return 'tech technology';
      case 'sci':
      case 'science':
        return 'science sci environment';
      case 'business':
        return 'business finance markets';
      case 'ent':
      case 'entertainment':
        return 'entertainment cinema film music';
      case 'international':
        return 'international world global';
      default:
        return category.toLowerCase();
    }
  }

  @override
  List<Article> getForYouArticles({Set<String>? interests}) {
    if (_cachedForYouArticles.isNotEmpty) {
      return _cachedForYouArticles;
    }
    return _sampleActive ? _fallback.getForYouArticles(interests: interests) : const [];
  }

  @override
  List<Article> getLocalArticles({String? city}) {
    final key = (city ?? 'New York').toLowerCase();
    if (_cachedLocalByCity.containsKey(key)) {
      return _cachedLocalByCity[key]!;
    }
    final fromCache = _cachedArticles.where((a) {
      if (city != null && city.isNotEmpty) {
        final c = city.toLowerCase();
        final wordRegex = RegExp('\\b${RegExp.escape(c)}\\b', caseSensitive: false);
        return (a.city?.toLowerCase() == c) ||
            a.tags.any((t) => t.toLowerCase() == c) ||
            wordRegex.hasMatch(a.title) ||
            wordRegex.hasMatch(a.summary);
      }
      return a.category == 'local';
    }).toList();
    if (fromCache.isNotEmpty) return fromCache;
    return _sampleActive ? _fallback.getLocalArticles(city: city) : const [];
  }

  @override
  List<Article> getBreakingArticles() {
    if (_cachedBreakingArticles.isNotEmpty) return _cachedBreakingArticles;
    final fromCache = _cachedArticles.where((a) => a.isBreaking).toList();
    if (fromCache.isNotEmpty) return fromCache;
    return _sampleActive ? _fallback.getBreakingArticles() : const [];
  }

  @override
  List<Article> getTrendingArticles() {
    if (_cachedTrendingArticles.isNotEmpty) return _cachedTrendingArticles;
    return _sampleActive ? _fallback.getTrendingArticles() : const [];
  }

  @override
  List<NewsCategory> getCategories() {
    return _cachedCategories.isNotEmpty ? _cachedCategories : _fallback.getCategories();
  }

  @override
  StoryCluster? getFullCoverageCluster() =>
      _cachedCluster ?? (_sampleActive ? _fallback.getFullCoverageCluster() : null);

  @override
  List<TimelineEvent> getClusterTimeline() {
    if (_cachedCluster != null) {
      return _cachedCluster!.timeline;
    }
    return _cachedTimeline ?? (_sampleActive ? _fallback.getClusterTimeline() : const []);
  }

  /// Real weather for [city] once loaded; sample weather only in sample mode;
  /// otherwise null (see [weatherStateFor]).
  @override
  WeatherSnapshot? getWeather(String city) {
    final key = city.toLowerCase();
    if (_cachedWeatherByCity.containsKey(key)) {
      return _cachedWeatherByCity[key]!;
    }
    return _sampleActive ? _fallback.getWeather(city) : null;
  }

  WidgetLoadState weatherStateFor(String city) {
    final key = city.toLowerCase();
    if (_cachedWeatherByCity.containsKey(key)) return WidgetLoadState.ready;
    if (_sampleActive) return WidgetLoadState.ready;
    if (_weatherLoading.contains(key)) return WidgetLoadState.loading;
    if (_weatherUnavailable.contains(key)) return WidgetLoadState.unavailable;
    return _hasCompletedSync ? WidgetLoadState.unavailable : WidgetLoadState.loading;
  }

  WeatherAttribution? weatherAttributionFor(String city) {
    final key = city.toLowerCase();
    if (_weatherAttributionByCity.containsKey(key)) return _weatherAttributionByCity[key];
    if (_sampleActive) return const WeatherAttribution(source: 'Sample data', isSample: true);
    return null;
  }

  static String _sectorKey(String? sector) =>
      (sector == null || sector.isEmpty || sector == 'All') ? 'all' : sector.toLowerCase();

  @override
  List<MarketTickerItem> getMarketTickers({String? sector}) {
    final sKey = _sectorKey(sector);
    if (sKey != 'all' && _cachedMarketTickersBySector.containsKey(sKey)) {
      return _cachedMarketTickersBySector[sKey]!;
    }
    if (sKey == 'all' && _marketsLoaded.contains('all')) return _cachedMarketTickers;
    if (_sampleActive) return _fallback.getMarketTickers(sector: sector);
    // A sector that has not loaded yet shows nothing rather than other sectors.
    return sKey == 'all' ? _cachedMarketTickers : const [];
  }

  WidgetLoadState marketsStateFor(String? sector) {
    final sKey = _sectorKey(sector);
    if (_sampleActive) return WidgetLoadState.ready;
    if (_marketsLoaded.contains(sKey)) return WidgetLoadState.ready;
    if (_marketsUnavailable.contains(sKey)) return WidgetLoadState.unavailable;
    return _hasCompletedSync && sKey == 'all' ? WidgetLoadState.unavailable : WidgetLoadState.loading;
  }

  MarketsAttribution? marketsAttributionFor(String? sector) {
    final sKey = _sectorKey(sector);
    if (_marketsAttributionBySector.containsKey(sKey)) return _marketsAttributionBySector[sKey];
    if (_sampleActive) return const MarketsAttribution(sources: ['Sample data'], delayed: false, isSample: true);
    return null;
  }

  /// Real trending topics; may be empty (the UI then hides the section).
  @override
  List<String> getTrendingTags() {
    if (_cachedTrendingTags.isNotEmpty) return _cachedTrendingTags;
    return _sampleActive ? _fallback.getTrendingTags() : const [];
  }

  @override
  List<AppNotification> getNotifications() {
    if (_cachedNotifications.isNotEmpty) return _cachedNotifications;
    return _sampleActive ? _fallback.getNotifications() : const [];
  }

  @override
  List<ArticleComment> getComments(String articleId) {
    if (_cachedCommentsByArticle.containsKey(articleId)) {
      return List<ArticleComment>.from(_cachedCommentsByArticle[articleId]!);
    }
    if (articleId == 'default' || articleId == 'seed-top-1' || articleId == 'art-hero-1') {
      if (_cachedCommentsByArticle.containsKey('seed-top-1')) {
        return List<ArticleComment>.from(_cachedCommentsByArticle['seed-top-1']!);
      }
      if (_cachedCommentsByArticle.containsKey('default')) {
        return List<ArticleComment>.from(_cachedCommentsByArticle['default']!);
      }
      return _sampleActive ? _fallback.getComments(articleId) : const [];
    }
    return const [];
  }

  @override
  List<String> getAvailableInterests() => _fallback.getAvailableInterests();

  @override
  List<SponsoredAd> getSponsoredAds({String? placement, String? category}) {
    if (_cachedAds.isNotEmpty) return _cachedAds;
    return _sampleActive ? _fallback.getSponsoredAds(placement: placement, category: category) : const [];
  }

  // =========================================================================
  // ASYNCHRONOUS LIVE API METHODS (Full Backend Integration)
  // =========================================================================

  /// Proactively synchronizes all core feeds and widgets from the backend.
  Future<void> syncAllAsync({String city = 'New York', Set<String>? interests}) async {
    _isSyncing = true;
    final responsesBefore = _backendResponses;
    try {
      await Future.wait([
        fetchArticlesAsync(limit: 50),
        fetchCategoriesAsync(),
        fetchForYouAsync(topics: interests, city: city),
        fetchLocalNewsAsync(city: city),
        fetchBreakingAsync(),
        fetchTrendingArticlesAsync(),
        fetchClustersAsync(),
        fetchWeatherAsync(city),
        fetchMarketTickersAsync(),
        fetchTrendingTagsAsync(),
        fetchNotificationsAsync(),
        fetchSponsoredAdsAsync(),
        fetchCommentsAsync('default'),
      ]).timeout(const Duration(seconds: 6));
    } catch (_) {
      // Backend may be offline or starting; real data already loaded stays.
    }
    _isSyncing = false;
    _hasCompletedSync = true;
    _lastSyncFailed = _backendResponses == responsesBefore;
  }

  /// Fetches articles from GET /api/news or GET /api/news/search.
  Future<List<Article>> fetchArticlesAsync({
    String? category,
    String? city,
    String? query,
    String? source,
    String? tag,
    String? sortBy,
    int limit = 25,
    int offset = 0,
  }) async {
    try {
      final isSearch = query != null && query.trim().isNotEmpty;
      final endpoint = isSearch ? '$baseUrl/news/search' : '$baseUrl/news';

      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      if (category != null && category != 'top' && category != 'all') {
        queryParams['category'] = category;
      }
      if (city != null && city.isNotEmpty) {
        queryParams['city'] = city;
      }
      if (source != null && source != 'all') {
        queryParams['source'] = source;
      }
      if (tag != null && tag.isNotEmpty) {
        queryParams['tag'] = tag;
      }
      if (sortBy != null && sortBy.isNotEmpty) {
        queryParams['sortBy'] = sortBy;
      }
      if (isSearch) {
        queryParams['q'] = query.trim();
      }

      final uri = Uri.parse(endpoint).replace(queryParameters: queryParams);
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['articles'] is List) {
          final articles = (data['articles'] as List)
              .map((item) => Article.fromJson(item as Map<String, dynamic>))
              .toList();
          _mergeArticles(articles);

          if (isSearch) {
            _lastSearchQueryKey = '${query.trim().toLowerCase()}|${source ?? 'all'}|${sortBy ?? 'latest'}';
            _cachedSearchArticles = articles;
          } else if (category != null && category != 'top' && category != 'all') {
            final catKey = '${category.toLowerCase()}|${source ?? 'all'}|${sortBy ?? 'latest'}';
            _articlesByCategory[catKey] = articles;
          } else if ((source == null || source == 'all') && city == null && tag == null) {
            _cachedArticles = articles;
          }
          return articles;
        }
      }
    } catch (_) {}
    return getArticles(category: category, city: city, query: query, source: source, sortBy: sortBy);
  }

  /// Fetches single article (and increments backend views) via GET /api/news/$id.
  Future<Article?> fetchArticleByIdAsync(String id) async {
    try {
      final encodedId = Uri.encodeComponent(id);
      final uri = Uri.parse('$baseUrl/news/$encodedId');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawArticle = (data['article'] as Map<String, dynamic>?) ?? data;
        final article = Article.fromJson(rawArticle);
        _articlesById[article.id] = article;
        final idx = _cachedArticles.indexWhere((a) => a.id == article.id);
        if (idx != -1) {
          _cachedArticles[idx] = article;
        }
        return article;
      }
    } catch (_) {}
    return getCachedArticleById(id);
  }

  /// Fetches personalized For You feed via GET /api/news/for_you.
  Future<List<Article>> fetchForYouAsync({
    Set<String>? topics,
    String? city,
    String? country,
    int limit = 25,
  }) async {
    try {
      final params = <String, String>{'limit': limit.toString()};
      if (topics != null && topics.isNotEmpty) {
        params['topics'] = topics.join(',');
      }
      if (city != null && city.isNotEmpty) {
        params['city'] = city;
      }
      if (country != null && country.isNotEmpty) {
        params['country'] = country;
      }

      final uri = Uri.parse('$baseUrl/news/for_you').replace(queryParameters: params);
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['articles'] is List) {
          final articles = (data['articles'] as List)
              .map((item) => Article.fromJson(item as Map<String, dynamic>))
              .toList();
          _mergeArticles(articles);
          _cachedForYouArticles = articles;
          return articles;
        }
      }
    } catch (_) {}
    return getForYouArticles(interests: topics);
  }

  /// Fetches local news feed via GET /api/news/local.
  Future<List<Article>> fetchLocalNewsAsync({String? city, String? country, int limit = 15}) async {
    try {
      final params = <String, String>{'limit': limit.toString()};
      if (city != null && city.isNotEmpty) params['city'] = city;
      if (country != null && country.isNotEmpty) params['country'] = country;

      final uri = Uri.parse('$baseUrl/news/local').replace(queryParameters: params);
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['articles'] is List) {
          final articles = (data['articles'] as List)
              .map((item) => Article.fromJson(item as Map<String, dynamic>))
              .toList();
          _mergeArticles(articles);
          _cachedLocalByCity[(city ?? 'New York').toLowerCase()] = articles;
          return articles;
        }
      }
    } catch (_) {}
    return getLocalArticles(city: city);
  }

  /// Fetches breaking news via GET /api/news/breaking.
  Future<List<Article>> fetchBreakingAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/news/breaking');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['articles'] is List) {
          final articles = (data['articles'] as List)
              .map((item) => Article.fromJson(item as Map<String, dynamic>))
              .toList();
          _mergeArticles(articles);
          _cachedBreakingArticles = articles;
          return articles;
        }
      }
    } catch (_) {}
    return getBreakingArticles();
  }

  /// Fetches trending articles via GET /api/news/trending.
  Future<List<Article>> fetchTrendingArticlesAsync({int limit = 10}) async {
    try {
      final uri = Uri.parse('$baseUrl/news/trending').replace(queryParameters: {'limit': limit.toString()});
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['articles'] is List) {
          final articles = (data['articles'] as List)
              .map((item) => Article.fromJson(item as Map<String, dynamic>))
              .toList();
          _mergeArticles(articles);
          _cachedTrendingArticles = articles;
          return articles;
        }
      }
    } catch (_) {}
    return getTrendingArticles();
  }

  /// Re-syncs the latest stories. The backend polls publishers every 15
  /// minutes on its own; forcing a poll (POST /api/news/refresh) is an
  /// admin-only operation, so readers just reload what is already ingested.
  Future<int> refreshFeedsAsync() async {
    try {
      await syncAllAsync();
    } catch (_) {}
    return 0;
  }

  /// Fetches Google News Full Coverage story clusters via GET /api/news/clusters.
  Future<List<StoryCluster>> fetchClustersAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/news/clusters');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['clusters'] is List) {
          final clusters = (data['clusters'] as List)
              .map((c) => StoryCluster.fromJson(c as Map<String, dynamic>))
              .toList();
          if (clusters.isNotEmpty) {
            _cachedClusters = clusters;
            _cachedCluster = clusters.first;
            if (clusters.first.timeline.isNotEmpty) {
              _cachedTimeline = clusters.first.timeline;
            }
          }
          return clusters;
        }
      }
    } catch (_) {}
    if (_cachedClusters.isNotEmpty) return _cachedClusters;
    final fallback = getFullCoverageCluster();
    return fallback == null ? const [] : [fallback];
  }

  /// Fetches a specific story cluster via GET /api/news/clusters/$id.
  Future<StoryCluster?> fetchClusterByIdAsync(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/news/clusters/$id');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawCluster = (data['cluster'] as Map<String, dynamic>?) ?? data;
        final cluster = StoryCluster.fromJson(rawCluster);
        _cachedCluster = cluster;
        if (cluster.timeline.isNotEmpty) {
          _cachedTimeline = cluster.timeline;
        }
        return cluster;
      }
    } catch (_) {}
    return getFullCoverageCluster();
  }

  /// Fetches categories catalog via GET /api/categories.
  Future<List<NewsCategory>> fetchCategoriesAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/categories');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['categories'] is List) {
          final cats = (data['categories'] as List)
              .map((c) => NewsCategory.fromJson(c as Map<String, dynamic>))
              .toList();
          if (cats.isNotEmpty) {
            _cachedCategories = cats;
          }
          return cats;
        }
      }
    } catch (_) {}
    return getCategories();
  }

  /// Fetches real weather from GET /api/widgets/weather?city=...
  /// 200 → `{ "weather": {...}, "source": "Open-Meteo", "attributionUrl": ..., "asOf": ... }`;
  /// 503 → `{ "error": ..., "weather": null }`. Returns null when unavailable
  /// (or the sample snapshot in sample mode).
  Future<WeatherSnapshot?> fetchWeatherAsync(String city) async {
    final key = city.toLowerCase();
    _weatherLoading.add(key);
    try {
      final uri = Uri.parse('$baseUrl/widgets/weather').replace(queryParameters: {'city': city});
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 6));
      final data = _tryDecodeMap(response.body);
      if (data != null || response.statusCode >= 400) {
        _markConnected();
      }
      final payload = data?['weather'];
      if (response.statusCode == 200 && payload is Map<String, dynamic>) {
        final snapshot = WeatherSnapshot.fromJson(payload);
        _cachedWeatherByCity[key] = snapshot;
        _weatherAttributionByCity[key] = WeatherAttribution(
          source: (data!['source'] as String?) ?? 'Open-Meteo',
          attributionUrl: data['attributionUrl'] as String?,
          asOf: DateTime.tryParse(data['asOf'] as String? ?? ''),
        );
        _weatherUnavailable.remove(key);
        return snapshot;
      }
      // 503 / malformed: drop any stale snapshot rather than show old numbers.
      _cachedWeatherByCity.remove(key);
      _weatherAttributionByCity.remove(key);
      _weatherUnavailable.add(key);
    } catch (_) {
      if (!_cachedWeatherByCity.containsKey(key)) _weatherUnavailable.add(key);
    } finally {
      _weatherLoading.remove(key);
    }
    return getWeather(city);
  }

  /// Fetches real market quotes from GET /api/widgets/markets?sector=...
  /// Backend responds with `{ "sector", "count", "markets": [...], "asOf",
  /// "delayed", "sources": [...] }`; `markets` may be empty.
  Future<List<MarketTickerItem>> fetchMarketTickersAsync({String? sector}) async {
    final sKey = _sectorKey(sector);
    try {
      final params = <String, String>{};
      if (sector != null && sector != 'All' && sector.isNotEmpty) {
        params['sector'] = sector;
      }
      final uri = Uri.parse('$baseUrl/widgets/markets').replace(queryParameters: params);
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        final listRaw = data is Map<String, dynamic> ? (data['markets'] ?? data['items']) : data;
        if (listRaw is List) {
          final tickers = listRaw
              .map((e) => MarketTickerItem.fromJson(e as Map<String, dynamic>))
              .toList();
          if (sKey != 'all') {
            _cachedMarketTickersBySector[sKey] = tickers;
          } else {
            _cachedMarketTickers = tickers;
          }
          if (data is Map<String, dynamic>) {
            final rawSources = data['sources'];
            _marketsAttributionBySector[sKey] = MarketsAttribution(
              sources: rawSources is List ? rawSources.whereType<String>().toList() : const [],
              delayed: data['delayed'] as bool? ?? true,
              asOf: DateTime.tryParse(data['asOf'] as String? ?? ''),
            );
          }
          _marketsLoaded.add(sKey);
          _marketsUnavailable.remove(sKey);
          return tickers;
        }
      } else {
        _markConnected();
      }
      if (!_marketsLoaded.contains(sKey)) _marketsUnavailable.add(sKey);
    } catch (_) {
      if (!_marketsLoaded.contains(sKey)) _marketsUnavailable.add(sKey);
    }
    return getMarketTickers(sector: sector);
  }

  /// Fetches trending tags from GET /api/widgets/trending
  /// Note: Backend responds with { "trendingTopics": [ ... ] }.
  Future<List<String>> fetchTrendingTagsAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/widgets/trending');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        final rawList = data is Map<String, dynamic> ? (data['trendingTopics'] ?? data['tags']) : data;
        if (rawList is List) {
          final tags = rawList.cast<String>();
          _cachedTrendingTags = tags;
          return tags;
        }
      }
    } catch (_) {}
    return getTrendingTags();
  }

  /// Fetches notifications from GET /api/notifications
  Future<List<AppNotification>> fetchNotificationsAsync() async {
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['notifications'] is List) {
          final notifications = (data['notifications'] as List)
              .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
              .toList();
          _cachedNotifications = notifications;
          return notifications;
        }
      }
    } catch (_) {}
    return getNotifications();
  }

  /// Marks every notification read for the signed-in reader via
  /// POST /api/notifications `{"all": true}`. Guests keep local-only state.
  Future<bool> markAllNotificationsReadAsync() async {
    _cachedNotifications = _cachedNotifications.map((n) => n.copyWith(isRead: true)).toList();
    if (_authToken == null || _authToken!.isEmpty) return false;
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'all': true}))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Marks a notification as read via POST /api/notifications
  Future<bool> markNotificationReadAsync(String id) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'id': id}))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final idx = _cachedNotifications.indexWhere((n) => n.id == id);
        if (idx != -1) {
          _cachedNotifications[idx] = _cachedNotifications[idx].copyWith(isRead: true);
        }
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Fetches article comments from GET /api/news/[id]/comments
  /// Note: Backend responds with { "articleId": id, "count": n, "comments": [ ... ] }.
  Future<List<ArticleComment>> fetchCommentsAsync(String articleId) async {
    try {
      final encodedId = Uri.encodeComponent(articleId);
      final uri = Uri.parse('$baseUrl/news/$encodedId/comments');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        final rawList = data is Map<String, dynamic> ? data['comments'] : data;
        if (rawList is List) {
          final seen = <String>{};
          final comments = rawList
              .map((c) => ArticleComment.fromJson(c as Map<String, dynamic>))
              .where((c) => seen.add(c.id))
              .toList();
          _cachedCommentsByArticle[articleId] = comments;
          return comments;
        }
      }
    } catch (_) {}
    return getComments(articleId);
  }

  /// Posts a new comment via POST /api/news/[id]/comments (requires sign-in).
  /// Returns the saved comment, or null on any failure. Use
  /// [submitCommentAsync] to learn why a post was rejected.
  Future<ArticleComment?> postCommentAsync(
    String articleId, {
    required String author,
    required String avatarUrl,
    required String text,
  }) async {
    final result = await submitCommentAsync(articleId, author: author, avatarUrl: avatarUrl, text: text);
    return result.data;
  }

  /// Posts a new comment via POST /api/news/[id]/comments.
  /// 201 → `{ "message", "comment": {...} }`; 401 → sign-in required;
  /// 422 → rejected by the spam filter (`error` explains why); 429 → too many.
  Future<ApiResult<ArticleComment>> submitCommentAsync(
    String articleId, {
    required String author,
    required String avatarUrl,
    required String text,
  }) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult(statusCode: 401, error: 'Sign in to join the discussion.');
    }
    try {
      final encodedId = Uri.encodeComponent(articleId);
      final uri = Uri.parse('$baseUrl/news/$encodedId/comments');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'author': author,
              'avatarUrl': avatarUrl,
              'text': text,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawComment = (data['comment'] as Map<String, dynamic>?) ?? data;
        final newComment = ArticleComment.fromJson(rawComment);
        final list = _cachedCommentsByArticle.putIfAbsent(articleId, () => []);
        list.removeWhere((c) => c.id == newComment.id);
        list.insert(0, newComment);
        return ApiResult(statusCode: response.statusCode, data: newComment);
      }
      return ApiResult.fromResponse(response.statusCode, response.body);
    } catch (_) {}
    return const ApiResult(statusCode: 0);
  }

  /// Toggles like on a comment via POST /api/comments/like
  Future<bool> toggleCommentLikeAsync(String commentId) async {
    final result = await likeCommentAsync(commentId);
    return result.ok;
  }

  /// Toggles like on a comment via POST /api/comments/like (requires sign-in).
  Future<ApiResult<void>> likeCommentAsync(String commentId) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult(statusCode: 401);
    }
    try {
      final uri = Uri.parse('$baseUrl/comments/like');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'commentId': commentId}))
          .timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) return ApiResult(statusCode: response.statusCode);
      return ApiResult.fromResponse(response.statusCode, response.body);
    } catch (_) {}
    return const ApiResult(statusCode: 0);
  }

  /// Deletes a comment the reader wrote (or any, for moderators) via
  /// DELETE /api/comments?id=<commentId>.
  Future<ApiResult<void>> deleteCommentAsync(String commentId) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult(statusCode: 401);
    }
    try {
      final uri = Uri.parse('$baseUrl/comments').replace(queryParameters: {'id': commentId});
      final response = await _client.delete(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        for (final list in _cachedCommentsByArticle.values) {
          list.removeWhere((c) => c.id == commentId);
        }
        return ApiResult(statusCode: response.statusCode);
      }
      return ApiResult.fromResponse(response.statusCode, response.body);
    } catch (_) {}
    return const ApiResult(statusCode: 0);
  }

  /// Reports another reader's comment via POST /api/comments/report
  /// `{"commentId", "reason": "spam"|"abuse"|"other"}` →
  /// `{"message", "hidden": bool}`. [ApiResult.data] is `hidden`.
  Future<ApiResult<bool>> reportCommentAsync(String commentId, {String reason = 'other'}) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult(statusCode: 401);
    }
    try {
      final uri = Uri.parse('$baseUrl/comments/report');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'commentId': commentId, 'reason': reason}))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final data = _tryDecodeMap(response.body);
        final hidden = data?['hidden'] == true;
        if (hidden) {
          for (final list in _cachedCommentsByArticle.values) {
            list.removeWhere((c) => c.id == commentId);
          }
        }
        return ApiResult(
          statusCode: 200,
          data: hidden,
          message: data?['message'] as String? ?? 'Thanks, our moderators will review this comment.',
        );
      }
      return ApiResult.fromResponse(response.statusCode, response.body);
    } catch (_) {}
    return const ApiResult(statusCode: 0);
  }

  /// Fetches sponsored ads from GET /api/ads
  Future<List<SponsoredAd>> fetchSponsoredAdsAsync({
    String? placement,
    String? category,
    String? format,
  }) async {
    try {
      final params = <String, String>{};
      if (placement != null) params['placement'] = placement;
      if (category != null && category != 'all') params['category'] = category;
      if (format != null) params['format'] = format;

      final uri = Uri.parse('$baseUrl/ads').replace(queryParameters: params);
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['ads'] is List) {
          final ads = (data['ads'] as List)
              .map((e) => SponsoredAd.fromJson(e as Map<String, dynamic>))
              .toList();
          if (placement == null && category == null && format == null) {
            _cachedAds = ads;
          }
          return ads;
        }
      }
    } catch (_) {}
    return getSponsoredAds(placement: placement, category: category);
  }

  /// Submits a new ad campaign via POST /api/ads (requires sign-in).
  /// On success [ApiResult.data] is the server status: `active` or
  /// `pending_review`. Only active campaigns are added to the local cache.
  Future<ApiResult<String>> createAdCampaignAsync(SponsoredAd ad) async {
    if (_authToken == null || _authToken!.isEmpty) {
      return const ApiResult(statusCode: 401, error: 'Sign in to submit a campaign.');
    }
    try {
      final uri = Uri.parse('$baseUrl/ads');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode(ad.toJson()))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = _tryDecodeMap(response.body);
        final status = (data?['status'] as String?) ??
            ((data?['ad'] is Map<String, dynamic>) ? (data!['ad'] as Map<String, dynamic>)['status'] as String? : null) ??
            'active';
        if (status == 'active') {
          final raw = data?['ad'];
          final saved = raw is Map<String, dynamic> ? _tryParseAd(raw) ?? ad : ad;
          _cachedAds = [saved, ..._cachedAds.where((a) => a.id != saved.id)];
        }
        return ApiResult(statusCode: response.statusCode, data: status, message: data?['message'] as String?);
      }
      return ApiResult.fromResponse(response.statusCode, response.body);
    } catch (_) {}
    return const ApiResult(statusCode: 0);
  }

  SponsoredAd? _tryParseAd(Map<String, dynamic> raw) {
    try {
      return SponsoredAd.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  /// Records ad click telemetry via POST /api/ads/click
  Future<void> recordAdClickAsync(String adId) async {
    try {
      final uri = Uri.parse('$baseUrl/ads/click');
      await _client
          .post(uri, headers: _headers(), body: jsonEncode({'adId': adId}))
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  // =========================================================================
  // AUTHENTICATION, USER PROFILE & PERSISTENCE API
  // =========================================================================

  /// Validates existing JWT token and loads user profile via GET /api/auth/me
  Future<User?> fetchCurrentUserAsync() async {
    if (_authToken == null || _authToken!.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/auth/me');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        _markConnected();
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawUser = (data['user'] as Map<String, dynamic>?) ?? data;
        return User.fromJson(rawUser);
      } else if (response.statusCode == 401) {
        setAuthToken(null);
      }
    } catch (_) {}
    return null;
  }

  /// Authenticates user via POST /api/auth/login.
  /// Returns {token, user} on success, {error} on 4xx rejection, or null on network error.
  Future<Map<String, dynamic>?> loginAsync(String email, String password) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/login');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 200 && data != null) {
        _markConnected();
        setAuthToken(data['token'] as String?);
        return data;
      }
      return {'error': data?['error'] ?? 'Invalid email or password.'};
    } catch (_) {
      return null;
    }
  }

  /// Authenticates / registers via Google 1-Tap OAuth endpoint POST /api/auth/google.
  /// Automatically requests a real Google ID token via Google Identity Services if configured.
  Future<Map<String, dynamic>?> loginWithGoogleAsync({
    String? idToken,
    String email = 'alex.rivera@readmore.org',
    String displayName = 'Alex Rivera',
    String? avatarUrl,
  }) async {
    try {
      final resolvedToken = idToken ?? await requestGoogleIdToken();
      final uri = Uri.parse('$baseUrl/auth/google');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              if (resolvedToken != null) 'idToken': resolvedToken,
              'email': email,
              'displayName': displayName,
              if (avatarUrl != null) 'avatarUrl': avatarUrl,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 200 && data != null) {
        _markConnected();
        setAuthToken(data['token'] as String?);
        return data;
      }
      return {'error': data?['error'] ?? 'Google Sign-In failed.'};
    } catch (_) {
      return null;
    }
  }

  /// Registers user via POST /api/auth/register.
  /// Returns {token, user} on 201, {error} on 4xx validation error, or null on network error.
  Future<Map<String, dynamic>?> registerAsync(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/register');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'email': email,
              'password': password,
              'displayName': displayName,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 201 && data != null) {
        _markConnected();
        setAuthToken(data['token'] as String?);
        return data;
      }
      return {'error': data?['error'] ?? 'Registration failed.'};
    } catch (_) {
      return null;
    }
  }

  /// Requests a 6-digit password reset code via POST /api/auth/forgot_password.
  Future<Map<String, dynamic>?> requestPasswordResetAsync(String email) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/forgot_password');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'email': email}))
          .timeout(const Duration(seconds: 4));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 200 && data != null) {
        return data;
      }
      return {'error': data?['error'] ?? 'Unable to issue reset code.'};
    } catch (_) {
      return null;
    }
  }

  /// Resets password using reset code via POST /api/auth/reset_password.
  Future<Map<String, dynamic>?> resetPasswordAsync({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/reset_password');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'email': email, 'code': token, 'newPassword': newPassword}),
          )
          .timeout(const Duration(seconds: 15));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 200 && data != null) {
        return data;
      }
      return {'error': data?['error'] ?? 'Password reset failed.'};
    } catch (_) {
      return null;
    }
  }

  /// Changes password for authenticated user via POST /api/auth/change_password.
  Future<Map<String, dynamic>?> changePasswordAsync({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_authToken == null) return {'error': 'Please sign in first.'};
    try {
      final uri = Uri.parse('$baseUrl/auth/change_password');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final data = _tryDecodeMap(response.body);
      if (response.statusCode == 200 && data != null) {
        // Changing the password signs out other sessions and issues a new token.
        final newToken = data['token'] as String?;
        if (newToken != null) setAuthToken(newToken);
        return data;
      }
      return {'error': data?['error'] ?? 'Unable to update password.'};
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? _tryDecodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches saved bookmarks via GET /api/user/bookmarks
  Future<List<Article>?> fetchBookmarksAsync() async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final raw = data['bookmarks'] as List<dynamic>? ?? const [];
        final articles = raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _mergeArticles(articles);
        return articles;
      }
    } catch (_) {}
    return null;
  }

  /// Saves bookmark via POST /api/user/bookmarks
  Future<bool> saveBookmarkAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'articleId': articleId}))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 201 || response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Removes bookmark via DELETE /api/user/bookmarks?articleId=...
  Future<bool> removeBookmarkAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/bookmarks').replace(queryParameters: {'articleId': articleId});
      final response = await _client.delete(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Fetches Read Later queue via GET /api/user/read_later
  Future<List<Article>?> fetchReadLaterAsync() async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/read_later');
      final response = await _client.get(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final raw = data['readLater'] as List<dynamic>? ?? const [];
        final articles = raw.map((e) => Article.fromJson(e as Map<String, dynamic>)).toList();
        _mergeArticles(articles);
        return articles;
      }
    } catch (_) {}
    return null;
  }

  /// Saves Read Later via POST /api/user/read_later
  Future<bool> saveReadLaterAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/read_later');
      final response = await _client
          .post(uri, headers: _headers(), body: jsonEncode({'articleId': articleId}))
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 201 || response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Removes Read Later via DELETE /api/user/read_later?articleId=...
  Future<bool> removeReadLaterAsync(String articleId) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/read_later').replace(queryParameters: {'articleId': articleId});
      final response = await _client.delete(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Records user telemetry interaction via POST /api/user/interaction
  Future<User?> recordInteractionAsync(
    String articleId,
    String type, {
    int dwellTimeSeconds = 0,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/user/interaction');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({
              'articleId': articleId,
              'type': type,
              'dwellTimeSeconds': dwellTimeSeconds,
            }),
          )
          .timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final data = _tryDecodeMap(response.body);
        if (data?['user'] is Map<String, dynamic>) {
          return User.fromJson(data!['user'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Updates user preferences and/or displayName via PUT /api/user/preferences
  Future<User?> updatePreferencesAsync({
    String? displayName,
    String? avatarUrl,
    List<String>? followedTopics,
    String? locationCity,
    String? locationCountry,
    bool? enableBreakingAlerts,
    bool? enableDailyBriefing,
    bool? audioAutoplay,
    bool? darkMode,
  }) async {
    if (_authToken == null) return null;
    try {
      final uri = Uri.parse('$baseUrl/user/preferences');
      final body = <String, dynamic>{};
      if (displayName != null) body['displayName'] = displayName;
      if (avatarUrl != null) body['avatarUrl'] = avatarUrl;
      if (followedTopics != null) body['followedTopics'] = followedTopics;
      if (locationCity != null) body['locationCity'] = locationCity;
      if (locationCountry != null) body['locationCountry'] = locationCountry;
      if (enableBreakingAlerts != null) body['enableBreakingAlerts'] = enableBreakingAlerts;
      if (enableDailyBriefing != null) body['enableDailyBriefing'] = enableDailyBriefing;
      if (audioAutoplay != null) body['audioAutoplay'] = audioAutoplay;
      if (darkMode != null) body['darkMode'] = darkMode;

      final response = await _client
          .put(uri, headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['user'] is Map<String, dynamic>) {
          return User.fromJson(data['user'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Upgrades subscription via POST /api/user/subscription
  Future<bool> upgradeSubscriptionAsync({
    required String plan,
    required String paymentMethod,
  }) async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/subscription');
      final response = await _client
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'plan': plan, 'paymentMethod': paymentMethod}),
          )
          .timeout(const Duration(seconds: 4));

      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Cancels subscription via DELETE /api/user/subscription
  Future<bool> cancelSubscriptionAsync() async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/subscription');
      final response = await _client.delete(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 4));
      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }

  /// Toggles ad-free preference via POST /api/user/toggle_ad_free
  Future<bool> toggleAdFreeAsync() async {
    if (_authToken == null) return false;
    try {
      final uri = Uri.parse('$baseUrl/user/toggle_ad_free');
      final response = await _client.post(uri, headers: _headers(jsonContent: false)).timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {}
    return false;
  }
}


/// Load state of a live widget (weather, markets).
enum WidgetLoadState { loading, ready, unavailable }

/// Where the weather on screen came from.
class WeatherAttribution {
  final String source;
  final String? attributionUrl;
  final DateTime? asOf;
  final bool isSample;

  const WeatherAttribution({
    required this.source,
    this.attributionUrl,
    this.asOf,
    this.isSample = false,
  });

  String get label => isSample ? 'Sample weather — not real data' : 'Weather: $source';
}

/// Where the market quotes on screen came from.
class MarketsAttribution {
  final List<String> sources;
  final bool delayed;
  final DateTime? asOf;
  final bool isSample;

  const MarketsAttribution({
    required this.sources,
    this.delayed = true,
    this.asOf,
    this.isSample = false,
  });

  String get label {
    if (isSample) return 'Sample prices — not real market data';
    final names = sources.isEmpty ? 'third-party feeds' : sources.join(', ');
    return 'Market data: $names${delayed ? ' · delayed' : ''}';
  }
}

/// Outcome of a write call that the UI needs to explain to the reader.
class ApiResult<T> {
  /// HTTP status, or 0 when the backend could not be reached.
  final int statusCode;
  final T? data;
  final String? error;
  final String? message;

  const ApiResult({required this.statusCode, this.data, this.error, this.message});

  factory ApiResult.fromResponse(int statusCode, String body) {
    String? error;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        error = (decoded['error'] ?? decoded['message']) as String?;
      }
    } catch (_) {}
    return ApiResult(statusCode: statusCode, error: error);
  }

  bool get ok => statusCode >= 200 && statusCode < 300;
  bool get needsSignIn => statusCode == 401;
  bool get isNetworkError => statusCode == 0;

  /// Reader-facing explanation of a failure.
  String get userMessage {
    if (statusCode == 429) return "You're commenting too fast. Try again in a minute.";
    if (statusCode == 0) return "Couldn't reach ReadMore. Check your connection and try again.";
    if (statusCode == 401) return 'Please sign in to continue.';
    if (statusCode == 403) return error ?? "You don't have permission to do that.";
    return error ?? 'Something went wrong. Please try again.';
  }
}

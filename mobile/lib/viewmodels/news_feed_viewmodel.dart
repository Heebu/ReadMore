import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:news_models/news_models.dart';
import '../data/mock/mock_data.dart';
import '../data/services/audio_briefing_service.dart';
import '../data/services/news_repository.dart';
import '../data/services/token_storage_service.dart';

/// Primary ViewModel driving feeds, category filters, city/edition sync,
/// search, trending hashtags, weather, markets, clusters, and the Morning Audio Briefing bar.
class NewsFeedViewModel extends ChangeNotifier {
  static const int briefingDurationSeconds = 300;
  static const List<String> availableCities = [
    'New York',
    'London',
    'Lagos',
    'Tokyo',
    'Paris',
    'San Francisco',
  ];
  static const List<String> marketSectors = [
    'All',
    'Indices',
    'Crypto',
    'Tech',
    'Commodities',
  ];

  final NewsRepository _repository;
  final TokenStorageService _storage;
  final AudioBriefingService _audioService;

  int _activeTabIndex = 0; // 0: Front Page, 1: Curated, 2: City, 3: Markets, 4: Desk
  String _selectedCategory = 'top';
  String _selectedCity = 'New York';
  String _selectedEdition = 'United States';
  String _selectedMarketSector = 'All';
  String _searchQuery = '';

  List<Article> _articles = List.of(MobileMockData.sampleArticles);
  List<Article> _forYouArticles = const [];
  List<Article> _localArticles = const [];
  List<Article> _searchResults = const [];
  List<Article> _breakingArticles = const [];
  List<NewsCategory> _categories = List.of(MobileMockData.categories);
  List<MarketTickerItem> _markets = List.of(MobileMockData.marketTicker);
  List<String> _trendingTags = List.of(MobileMockData.trendingTags);
  WeatherSnapshot _weather = MobileMockData.cityWeatherMap['New York']!;
  StoryCluster _fullCoverageCluster = MobileMockData.fullCoverageCluster;

  bool _isSyncing = false;
  bool _isSearching = false;

  // Morning Intelligence Briefing Dock
  bool _showBottomBriefing = true;
  bool _isBriefingPlaying = false;
  int _briefingElapsedSeconds = 0;
  Timer? _briefingTimer;
  Timer? _searchDebounce;

  NewsFeedViewModel({
    required NewsRepository repository,
    required TokenStorageService storage,
    AudioBriefingService? audioService,
    bool autoLoad = true,
  })  : _repository = repository,
        _storage = storage,
        _audioService = audioService ?? AudioBriefingService() {
    _selectedCity = _storage.getCity() ?? 'New York';
    _selectedEdition = _storage.getEdition() ?? _editionForCity(_selectedCity);
    _weather = _repository.getFallbackWeather(_selectedCity);
    _localArticles = _computeLocalFallback(_selectedCity);
    _forYouArticles = _articles;
    if (autoLoad) {
      initializeFeed();
    }
  }

  int get activeTabIndex => _activeTabIndex;
  String get selectedCategory => _selectedCategory;
  String get selectedCity => _selectedCity;
  String get selectedEdition => _selectedEdition;
  String get selectedMarketSector => _selectedMarketSector;
  String get searchQuery => _searchQuery;

  List<Article> get articles => _articles;
  List<Article> get forYouArticles =>
      _forYouArticles.isNotEmpty ? _forYouArticles : _articles;
  List<Article> get localArticles => _localArticles;
  List<Article> get searchResults =>
      _searchQuery.trim().isEmpty ? _articles : _searchResults;
  List<Article> get breakingArticles => _breakingArticles.isNotEmpty
      ? _breakingArticles
      : _articles.where((a) => a.isBreaking).toList();
  List<NewsCategory> get categories => _categories;
  List<MarketTickerItem> get markets {
    if (_selectedMarketSector == 'All') return _markets;
    final filtered = _markets
        .where((m) =>
            m.sector.toLowerCase() == _selectedMarketSector.toLowerCase())
        .toList();
    return filtered.isNotEmpty ? filtered : _markets;
  }

  List<String> get trendingTags => _trendingTags;
  WeatherSnapshot get currentWeather => _weather;
  StoryCluster get fullCoverageCluster => _fullCoverageCluster;
  List<TimelineEvent> get clusterTimeline => _repository.getFallbackTimeline();

  bool get isBackendConnected => _repository.isBackendConnected;
  bool get isSyncing => _isSyncing;
  bool get isSearching => _isSearching;

  bool get showBottomBriefing => _showBottomBriefing;
  bool get isBriefingPlaying => _isBriefingPlaying;
  int get briefingElapsedSeconds => _briefingElapsedSeconds;
  double get briefingProgress =>
      (_briefingElapsedSeconds / briefingDurationSeconds).clamp(0.0, 1.0);
  String get briefingElapsedFormatted =>
      _formatSeconds(_briefingElapsedSeconds);
  String get briefingTotalFormatted =>
      _formatSeconds(briefingDurationSeconds);

  /// Filtered articles for the active Front Page category pill.
  List<Article> get filteredArticles {
    if (_selectedCategory == 'for_you' || _selectedCategory == 'for-you') {
      return forYouArticles;
    }
    if (_selectedCategory == 'local') {
      return _localArticles;
    }
    if (_selectedCategory == 'top') {
      return _dedupeArticles(_articles);
    }
    final matched = _articles
        .where((a) =>
            a.category.toLowerCase() == _selectedCategory.toLowerCase())
        .toList();
    return _dedupeArticles(matched);
  }

  Article? get heroArticle =>
      filteredArticles.isNotEmpty ? filteredArticles.first : null;

  List<Article> _dedupeArticles(List<Article> items) {
    final seenIds = <String>{};
    final out = <Article>[];
    for (final a in items) {
      if (seenIds.add(a.id)) {
        out.add(a);
      }
    }
    return out;
  }

  static String _editionForCity(String city) {
    switch (city.toLowerCase()) {
      case 'london':
        return 'United Kingdom';
      case 'lagos':
        return 'Nigeria';
      case 'tokyo':
        return 'Japan';
      case 'paris':
        return 'France';
      default:
        return 'United States';
    }
  }

  List<Article> _computeLocalFallback(String city) {
    final normalized = city.toLowerCase();
    return _articles
        .where((a) =>
            (a.city ?? '').toLowerCase() == normalized ||
            a.title.toLowerCase().contains(normalized))
        .toList();
  }

  Future<void> initializeFeed({Set<String>? userTopics}) async {
    _isSyncing = true;
    notifyListeners();

    await _repository.syncAllAsync(city: _selectedCity, interests: userTopics);
    _hydrateFromRepository(userTopics: userTopics);

    _isSyncing = false;
    notifyListeners();
  }

  Future<void> refreshAll({Set<String>? userTopics}) async {
    _isSyncing = true;
    notifyListeners();
    await _repository.refreshFeedsAsync();
    await _repository.syncAllAsync(city: _selectedCity, interests: userTopics);
    _hydrateFromRepository(userTopics: userTopics);
    _isSyncing = false;
    notifyListeners();
  }

  void _hydrateFromRepository({Set<String>? userTopics}) {
    final loaded = _repository.getCachedArticles();
    if (loaded.isNotEmpty) {
      _articles = _dedupeArticles(loaded);
    }
    _categories = _repository.getFallbackCategories();
    _markets = _repository.getFallbackMarkets();
    _trendingTags = _repository.getFallbackTrendingTags();
    _weather = _repository.getFallbackWeather(_selectedCity);
    _fullCoverageCluster = _repository.getFallbackCluster();
    _breakingArticles = _articles.where((a) => a.isBreaking).toList();
    final local = _repository.getCachedArticles(city: _selectedCity);
    _localArticles =
        local.isNotEmpty ? local : _computeLocalFallback(_selectedCity);
    final forYou = _repository.getCachedArticles(category: 'for_you');
    _forYouArticles = forYou.isNotEmpty ? forYou : _articles;
  }

  void selectTab(int index) {
    _activeTabIndex = index;
    if (index == 0 && _searchQuery.isNotEmpty) {
      _searchQuery = '';
      _searchResults = const [];
    }
    notifyListeners();
  }

  Future<void> setSelectedCategory(String slug) async {
    _selectedCategory = slug;
    notifyListeners();

    if (slug == 'for_you' || slug == 'for-you') {
      final list = await _repository.fetchForYouAsync(city: _selectedCity);
      if (list.isNotEmpty) {
        _forYouArticles = list;
        notifyListeners();
      }
    } else if (slug == 'local') {
      await setCity(_selectedCity, syncEdition: false);
    } else if (slug != 'top') {
      final page = await _repository.fetchArticlesAsync(category: slug, limit: 30);
      if (page.articles.isNotEmpty) {
        _articles = _dedupeArticles([..._articles, ...page.articles]);
        notifyListeners();
      }
    }
  }

  Future<void> setCity(String city, {bool syncEdition = true}) async {
    _selectedCity = city;
    if (syncEdition) {
      _selectedEdition = _editionForCity(city);
    }
    await _storage.saveLocation(_selectedCity, _selectedEdition);
    _weather = _repository.getFallbackWeather(city);
    _localArticles = _computeLocalFallback(city);
    notifyListeners();

    final results = await Future.wait([
      _repository.fetchWeatherAsync(city),
      _repository.fetchLocalNewsAsync(city: city, country: _selectedEdition),
    ]);
    _weather = results[0] as WeatherSnapshot;
    final remoteLocal = results[1] as List<Article>;
    if (remoteLocal.isNotEmpty) {
      _localArticles = remoteLocal;
    }
    notifyListeners();
  }

  Future<void> setEdition(String edition) async {
    _selectedEdition = edition;
    await _storage.saveLocation(_selectedCity, _selectedEdition);
    notifyListeners();
    final updated = await _repository.fetchForYouAsync(
      city: _selectedCity,
      country: edition,
    );
    if (updated.isNotEmpty) {
      _forYouArticles = updated;
      notifyListeners();
    }
  }

  Future<void> setMarketSector(String sector) async {
    _selectedMarketSector = sector;
    notifyListeners();
    final fetched = await _repository.fetchMarketTickersAsync(sector: sector);
    if (fetched.isNotEmpty && sector == 'All') {
      _markets = fetched;
      notifyListeners();
    }
  }

  void setSearchQuery(String query, {bool immediate = false}) {
    _searchQuery = query.trim();
    _searchDebounce?.cancel();
    if (_searchQuery.isEmpty) {
      _searchResults = const [];
      _isSearching = false;
      notifyListeners();
      return;
    }

    _searchResults = _repository.getCachedArticles(query: _searchQuery);
    _isSearching = true;
    notifyListeners();

    Future<void> runSearch() async {
      final res =
          await _repository.fetchArticlesAsync(query: _searchQuery, limit: 30);
      _searchResults = res.articles.isNotEmpty
          ? res.articles
          : _repository.getCachedArticles(query: _searchQuery);
      _isSearching = false;
      notifyListeners();
    }

    if (immediate) {
      runSearch();
    } else {
      _searchDebounce = Timer(const Duration(milliseconds: 220), runSearch);
    }
  }

  void searchByHashtag(String tag) {
    final cleaned = tag.replaceFirst('#', '').trim();
    setSearchQuery(cleaned, immediate: true);
  }

  void toggleBriefingPlayback() {
    _showBottomBriefing = true;
    _isBriefingPlaying = !_isBriefingPlaying;
    if (_isBriefingPlaying) {
      _startBriefingTimer();
      final headlines = _articles.take(3).map((a) => a.title).join('. ');
      _audioService.speak(
        'ReadMore Morning Intelligence Briefing for $_selectedCity. $headlines',
      );
    } else {
      _briefingTimer?.cancel();
      _audioService.stop();
    }
    notifyListeners();
  }

  void dismissBriefingBar() {
    _showBottomBriefing = false;
    _isBriefingPlaying = false;
    _briefingTimer?.cancel();
    _audioService.stop();
    notifyListeners();
  }

  void _startBriefingTimer() {
    _briefingTimer?.cancel();
    _briefingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isBriefingPlaying) return;
      if (_briefingElapsedSeconds < briefingDurationSeconds) {
        _briefingElapsedSeconds += 1;
      } else {
        _isBriefingPlaying = false;
        _briefingElapsedSeconds = 0;
        _briefingTimer?.cancel();
      }
      notifyListeners();
    });
  }

  String _formatSeconds(int total) {
    final mins = (total ~/ 60).toString().padLeft(2, '0');
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  void dispose() {
    _briefingTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }
}

import 'dart:async';
import 'dart:io';
import 'package:news_models/news_models.dart';
import '../storage/database_service.dart';
import '../user/engagement_service.dart' show uniqueId;
import 'feed_catalog.dart';
import 'rss_parser.dart';

/// Central store for news articles, clusters, comments, ads, notifications, and background ingestion
class NewsRepository {
  final RssParser _parser;
  final DatabaseService? _db;
  final Map<String, Article> _articles = {};
  final Map<String, StoryCluster> _clusters = {};
  final Map<String, List<ArticleComment>> _comments = {};
  final Map<String, SponsoredAd> _ads = {};
  final List<AppNotification> _notifications = [];

  Timer? _pollingTimer;
  bool _isIngesting = false;

  static const Map<String, String> _legacyIdAliases = {
    'art-hero-1': 'seed-top-1',
    'art-tech-1': 'seed-tech-1',
    'art-bus-1': 'seed-business-1',
    'art-sci-1': 'seed-science-1',
    'art-sport-1': 'seed-sports-1',
    'art-ent-1': 'seed-ent-1',
    'art-local-ny': 'seed-local-1',
    'art-local-london': 'seed-local-london',
    'art-local-tokyo': 'seed-local-tokyo',
    'art-local-lagos': 'seed-local-lagos',
    'art-local-paris': 'seed-local-paris',
    'art-local-sf': 'seed-local-sf',
    'persp-bbc-1': 'cluster-alt-1',
    'persp-bloomberg-1': 'cluster-alt-2',
    'persp-techcrunch-1': 'cluster-alt-3',
  };

  static const Set<String> _stopAndPromoWords = {
    'about', 'after', 'again', 'against', 'almost', 'alone', 'along', 'already',
    'also', 'although', 'always', 'among', 'another', 'around', 'because',
    'before', 'being', 'below', 'between', 'both', 'could', 'doing', 'during',
    'each', 'either', 'enough', 'every', 'first', 'following', 'found', 'from',
    'further', 'great', 'have', 'having', 'here', 'hers', 'herself', 'himself',
    'into', 'itself', 'just', 'large', 'last', 'later', 'least', 'less', 'like',
    'likely', 'made', 'make', 'many', 'might', 'more', 'most', 'much', 'must',
    'neither', 'never', 'news', 'next', 'none', 'nothing', 'often', 'only',
    'other', 'others', 'ourselves', 'over', 'part', 'people', 'perhaps',
    'report', 'reports', 'said', 'same', 'several', 'should', 'since', 'some',
    'something', 'still', 'story', 'such', 'than', 'that', 'their', 'theirs',
    'them', 'themselves', 'then', 'there', 'these', 'they', 'thing', 'things',
    'think', 'this', 'those', 'though', 'through', 'time', 'today', 'under',
    'until', 'very', 'want', 'water', 'well', 'were', 'what', 'when', 'where',
    'whether', 'which', 'while', 'whom', 'whose', 'will', 'with', 'within',
    'without', 'would', 'year', 'years', 'your', 'yours',
    // E-commerce / shopping deal boilerplate
    'best', 'early', 'black', 'friday', 'cyber', 'monday', 'deal', 'deals',
    'sale', 'sales', 'save', 'discount', 'discounts', 'price', 'prices',
    'cheap', 'cheapest', 'promo', 'code', 'codes', 'coupon', 'coupons',
    'amazon', 'walmart', 'target', 'bestbuy', 'buying', 'guide', 'review',
    'reviews', 'worth', 'right', 'grab', 'picks', 'lowest', 'ever', 'ahead',
  };

  /// [seedDemoContent] loads clearly labelled demo stories, comments, ads
  /// and notifications for development. They are kept in memory only and are
  /// never published in feeds or sitemaps.
  NewsRepository({
    RssParser? parser,
    DatabaseService? db,
    bool seedDemoContent = true,
    this.retention = const Duration(days: 30),
    this.maxArticles = 20000,
  })  : _parser = parser ?? RssParser(),
        _db = db {
    _loadPersistedArticles();
    if (seedDemoContent) {
      _seedDefaultArticles();
      _seedDefaultComments();
      _seedDefaultNotifications();
    }
    _loadAds(seedDemo: seedDemoContent);
  }

  /// Articles older than this are pruned unless a reader saved them.
  final Duration retention;

  /// Hard cap on stored articles (oldest unsaved articles go first).
  final int maxArticles;

  /// IDs of demo content, which must never reach crawlers or the database.
  final Set<String> _demoIds = {};

  bool isDemoArticle(Article a) => _demoIds.contains(a.id) || a.source.domain == demoDomain;

  static const demoDomain = 'example.com';

  int get articleCount => _articles.length;

  void _loadPersistedArticles() {
    final db = _db;
    if (db == null) return;
    for (final a in db.loadArticles()) {
      _articles[a.id] = a;
    }
    _rebuildClustersFromArticles();
  }

  /// Restores Full Coverage clusters from the persisted `clusterId` of each
  /// article (`cluster_<primaryArticleId>`).
  void _rebuildClustersFromArticles() {
    final groups = <String, List<Article>>{};
    for (final a in _articles.values) {
      final cid = a.clusterId;
      if (cid != null && cid.startsWith('cluster_')) groups.putIfAbsent(cid, () => []).add(a);
    }
    groups.forEach((cid, members) {
      if (members.length < 2) return;
      final primaryId = cid.substring('cluster_'.length);
      final primary = members.firstWhere((m) => m.id == primaryId, orElse: () => members.first);
      final others = members.where((m) => m.id != primary.id).take(4).toList()
        ..sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
      final latest = members.map((m) => m.publishedAt).reduce((a, b) => a.isAfter(b) ? a : b);
      _clusters[cid] = StoryCluster(
        id: cid,
        topicHeadline: primary.title,
        category: primary.category,
        primaryArticle: primary,
        alternativePerspectives: others,
        timeline: _buildClusterTimeline(primary, others),
        updatedAt: latest,
      );
    });
  }

  void _persist(Iterable<Article> articles) {
    final db = _db;
    if (db == null) return;
    final real = articles.where((a) => !isDemoArticle(a)).toList();
    if (real.isEmpty) return;
    try {
      db.upsertArticles(real);
    } catch (e) {
      stderr.writeln('[store] failed to persist ${real.length} articles: $e');
    }
  }

  /// Removes articles past [retention] (or beyond [maxArticles]) that no
  /// reader has saved. Returns how many were removed.
  int pruneArticles({DateTime? now}) {
    final cutoff = (now ?? DateTime.now()).subtract(retention);
    final saved = _db?.getAllSavedArticleIds() ?? const <String>{};
    bool keep(Article a) => saved.contains(a.id) || _demoIds.contains(a.id);

    final remove = <String>{
      for (final a in _articles.values)
        if (a.publishedAt.isBefore(cutoff) && !keep(a)) a.id,
    };
    final remaining = _articles.length - remove.length;
    if (remaining > maxArticles) {
      final oldest = _articles.values.where((a) => !remove.contains(a.id) && !keep(a)).toList()
        ..sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
      remove.addAll(oldest.take(remaining - maxArticles).map((a) => a.id));
    }
    if (remove.isEmpty) return 0;

    remove.forEach(_articles.remove);
    _clusters.removeWhere(
      (_, c) => remove.contains(c.primaryArticle.id) ||
          c.alternativePerspectives.every((p) => remove.contains(p.id)),
    );
    _db?.deleteArticles(remove);
    return remove.length;
  }

  /// Start automatic background polling at specified interval (e.g. every 15 minutes)
  void startAutoPolling({Duration interval = const Duration(minutes: 15)}) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(interval, (_) => refreshAllFeeds());
    // Initial fetch in background
    refreshAllFeeds();
  }

  void stopAutoPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Refreshes all feeds concurrently from external RSS feeds
  /// When the last ingestion finished, and how many feeds answered.
  DateTime? lastIngestAt;
  int lastIngestFeedsOk = 0;

  Future<int> refreshAllFeeds() async {
    if (_isIngesting) return 0;
    _isIngesting = true;
    var okFeeds = 0;
    try {
      final results = await Future.wait(
        FeedCatalog.feeds.map((feed) async {
          try {
            final items = await _parser.fetchFeed(feed);
            if (items.isNotEmpty) okFeeds++;
            return items;
          } catch (e) {
            stderr.writeln('[feeds] ${feed.id}: ingest failed: $e');
            return const <Article>[];
          }
        }),
      );
      final newCount = addArticles(results.expand((items) => items));
      final pruned = pruneArticles();
      if (newCount > 0 || pruned > 0) {
        stdout.writeln('[feeds] ingested $newCount new articles, pruned $pruned, stored ${_articles.length}');
      }
      lastIngestAt = DateTime.now().toUtc();
      lastIngestFeedsOk = okFeeds;
      return newCount;
    } finally {
      _isIngesting = false;
    }
  }

  /// Adds newly fetched articles: skips stale items (older than [retention])
  /// and duplicates (same ID or headline), clusters related coverage, and
  /// persists the result. Returns how many were added.
  int addArticles(Iterable<Article> items) {
    final seenTitles = <String>{for (final a in _articles.values) _normalizeTitle(a.title)};
    final cutoff = DateTime.now().subtract(retention);
    final touched = <String>{};
    var added = 0;
    for (final item in items) {
      if (item.publishedAt.isBefore(cutoff)) continue;
      if (_articles.containsKey(item.id) || !seenTitles.add(_normalizeTitle(item.title))) continue;
      _articles[item.id] = item;
      added++;
      touched.addAll(_checkAndClusterArticle(item) ?? [item.id]);
    }
    _persist(touched.map((id) => _articles[id]).whereType<Article>());
    return added;
  }


  String _normalizeTitle(String title) {
    return title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  // ==========================================
  // ARTICLES QUERYING WITH EXTENDED PARAMETERS
  // ==========================================

  ({List<Article> articles, int total}) getArticlesWithTotal({
    String? category,
    String? country,
    String? city,
    String? source,
    String? tag,
    String sortBy = 'latest',
    int limit = 20,
    int offset = 0,
  }) {
    var list = _articles.values.toList();

    // 1. Category Filter
    if (category != null && category.isNotEmpty && category != 'top' && category != 'all') {
      list = list.where((a) => a.category.toLowerCase() == category.toLowerCase()).toList();
    }

    // 2. Country Filter
    if (country != null && country.isNotEmpty && country != 'global') {
      list = list.where((a) => a.country?.toLowerCase() == country.toLowerCase()).toList();
    }

    // 3. City Filter
    if (city != null && city.isNotEmpty) {
      list = list.where((a) => _matchesCity(a, city)).toList();
    }

    // 4. Source Filter
    if (source != null && source.isNotEmpty && source != 'all') {
      final s = source.toLowerCase();
      list = list.where((a) {
        return a.source.slug.toLowerCase() == s ||
            a.source.id.toLowerCase() == s ||
            a.source.name.toLowerCase().contains(s) ||
            a.source.domain.toLowerCase().contains(s);
      }).toList();
    }

    // 5. Tag Filter
    if (tag != null && tag.isNotEmpty) {
      final t = tag.toLowerCase().replaceAll('#', '');
      list = list.where((a) => a.tags.any((item) => item.toLowerCase() == t)).toList();
    }

    // 6. Sorting
    switch (sortBy.toLowerCase()) {
      case 'most_read':
      case 'popular':
      case 'views':
        list.sort((a, b) => b.viewCount.compareTo(a.viewCount));
      case 'trending':
        list.sort((a, b) => (b.viewCount + b.likeCount * 3).compareTo(a.viewCount + a.likeCount * 3));
      case 'likes':
        list.sort((a, b) => b.likeCount.compareTo(a.likeCount));
      case 'latest':
      default:
        list.sort((a, b) {
          if (category == null || category == 'top' || category == 'all') {
            final aPromo = _isShoppingOrDealTitle(a.title) ? 1 : 0;
            final bPromo = _isShoppingOrDealTitle(b.title) ? 1 : 0;
            if (aPromo != bPromo) return aPromo.compareTo(bPromo);
          }
          return b.publishedAt.compareTo(a.publishedAt);
        });
    }

    // 7. Deduplicate by normalized title while preserving sort order
    final seenTitles = <String>{};
    list = list.where((a) => seenTitles.add(_normalizeTitle(a.title))).toList();

    final total = list.length;
    if (offset >= list.length) {
      return (articles: <Article>[], total: total);
    }
    final end = (offset + limit).clamp(0, list.length);
    return (articles: list.sublist(offset, end), total: total);
  }

  List<Article> getArticles({
    String? category,
    String? country,
    String? city,
    String? source,
    String? tag,
    String sortBy = 'latest',
    int limit = 20,
    int offset = 0,
  }) {
    return getArticlesWithTotal(
      category: category,
      country: country,
      city: city,
      source: source,
      tag: tag,
      sortBy: sortBy,
      limit: limit,
      offset: offset,
    ).articles;
  }

  Article? getArticleById(String id) {
    final direct = _articles[id];
    if (direct != null) return direct;
    final mapped = _legacyIdAliases[id];
    if (mapped != null) return _articles[mapped];
    return null;
  }

  Article? getArticleBySlug(String slug) {
    for (final article in _articles.values) {
      if (article.slug == slug) return article;
    }
    return null;
  }

  List<Article> getBreakingNews({int limit = 5}) {
    final list = _articles.values
        .where((a) => a.isBreaking && !_isShoppingOrDealTitle(a.title))
        .toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final seen = <String>{};
    return list.where((a) => seen.add(_normalizeTitle(a.title))).take(limit).toList();
  }

  List<Article> getTrending({int limit = 10}) {
    final list = _articles.values
        .where((a) => !_isShoppingOrDealTitle(a.title))
        .toList()
      ..sort((a, b) => (b.viewCount + b.likeCount * 3).compareTo(a.viewCount + a.likeCount * 3));
    final seen = <String>{};
    return list.where((a) => seen.add(_normalizeTitle(a.title))).take(limit).toList();
  }

  bool _matchesCity(Article a, String city) {
    final c = city.trim().toLowerCase();
    if (c.isEmpty) return true;
    if (a.city?.toLowerCase() == c) return true;
    if (a.tags.any((t) => t.toLowerCase() == c)) return true;
    final wordRegex = RegExp('\\b${RegExp.escape(c)}\\b', caseSensitive: false);
    return wordRegex.hasMatch(a.title) || wordRegex.hasMatch(a.summary);
  }

  List<Article> getLocalNews({String? city, String? country, int limit = 15}) {
    var list = <Article>[];
    if (city != null && city.trim().isNotEmpty) {
      list = _articles.values.where((a) => _matchesCity(a, city)).toList();
      // Prioritize dedicated local-category dispatches, then newest
      list.sort((a, b) {
        final aIsLocal = a.category == 'local' ? 1 : 0;
        final bIsLocal = b.category == 'local' ? 1 : 0;
        if (aIsLocal != bIsLocal) return bIsLocal.compareTo(aIsLocal);
        return b.publishedAt.compareTo(a.publishedAt);
      });
      final seen = <String>{};
      return list.where((a) => seen.add(_normalizeTitle(a.title))).take(limit).toList();
    }

    list = _articles.values.where((a) {
      if (country != null && a.country != null && a.country!.toLowerCase() == country.toLowerCase()) {
        return true;
      }
      return a.category == 'local';
    }).toList();

    list.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final seen = <String>{};
    return list.where((a) => seen.add(_normalizeTitle(a.title))).take(limit).toList();
  }

  ({List<Article> articles, int total}) searchWithTotal(
    String query, {
    String? category,
    String? source,
    String? country,
    String? city,
    String sortBy = 'relevance',
    int limit = 20,
    int offset = 0,
  }) {
    final raw = query.trim();
    if (raw.isEmpty) {
      return (articles: <Article>[], total: 0);
    }

    // Split hashtag / CamelCase / acronym queries cleanly (e.g. "#AIAgents" -> ["ai", "agents"])
    final cleaned = raw.replaceAll('#', '');
    final camelSplit = cleaned
        .replaceAllMapped(RegExp(r'([A-Z]+)([A-Z][a-z])'), (m) => '${m.group(1)} ${m.group(2)}')
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m.group(1)} ${m.group(2)}')
        .replaceAllMapped(RegExp(r'([A-Za-z])(\d)'), (m) => '${m.group(1)} ${m.group(2)}')
        .toLowerCase();
    final q = cleaned.toLowerCase();
    final qCompact = q.replaceAll(RegExp(r'[^a-z0-9]'), '');
    final tokens = camelSplit
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 2)
        .toList();

    var matches = _articles.values.where((a) {
      final doc = _searchDocs[a] ??= _SearchDoc.of(a, _categorySearchTerms(a.category));
      final titleLower = doc.title;
      final summaryLower = doc.summary;
      final catLower = doc.category;
      final subLower = doc.subcategory;
      final sourceLower = doc.source;
      final tagsLower = doc.tags;

      var matchesQuery = titleLower.contains(q) ||
          summaryLower.contains(q) ||
          catLower.contains(q) ||
          subLower.contains(q) ||
          tagsLower.any((t) => t.contains(q)) ||
          sourceLower.contains(q);

      if (!matchesQuery && qCompact.length >= 3) {
        if (doc.compact.contains(qCompact)) {
          matchesQuery = true;
        }
      }

      if (!matchesQuery && tokens.length > 1) {
        matchesQuery = tokens.every((tok) => doc.haystack.contains(tok));
      }

      if (!matchesQuery) return false;

      if (category != null && category.isNotEmpty && category != 'all') {
        if (a.category.toLowerCase() != category.toLowerCase()) return false;
      }

      if (source != null && source.isNotEmpty && source != 'all') {
        final s = source.toLowerCase();
        if (a.source.slug.toLowerCase() != s &&
            a.source.id.toLowerCase() != s &&
            !a.source.name.toLowerCase().contains(s)) {
          return false;
        }
      }

      return true;
    }).toList();

    if (sortBy == 'latest') {
      matches.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    } else if (sortBy == 'popular' || sortBy == 'most_read') {
      matches.sort((a, b) => b.viewCount.compareTo(a.viewCount));
    } else {
      matches.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    }

    final seenTitles = <String>{};
    matches = matches.where((a) => seenTitles.add(_normalizeTitle(a.title))).toList();

    final total = matches.length;
    if (offset >= matches.length) {
      return (articles: <Article>[], total: total);
    }
    final end = (offset + limit).clamp(0, matches.length);
    return (articles: matches.sublist(offset, end), total: total);
  }

  static String _categorySearchTerms(String category) {
    final c = category.toLowerCase();
    switch (c) {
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
        return c;
    }
  }

  /// Lower-cased search text, computed once per article object (a changed
  /// article is a new object, so the cache never goes stale).
  final Expando<_SearchDoc> _searchDocs = Expando('search');

  List<Article> search(String query, {int limit = 20}) {
    return searchWithTotal(query, limit: limit).articles;
  }

  static const Set<String> _ignoredTrendingTokens = {
    'showtypes', 'uncategorized', 'sponsored', 'shopping', 'homepage',
    'newsletter', 'podcast', 'video', 'videos', 'live', 'updates', 'latest',
    'features', 'sections', 'misc', 'general', 'articles', 'archive', 'blog',
    'more', 'read', 'global', 'world', 'top', 'feed', 'rss', 'post', 'posts',
  };

  /// Dynamically extracts trending hashtags from real articles in the repository
  /// so clicking any tag in Search/Explore always resolves to real stories.
  List<String> getDynamicTrendingTopics({int limit = 10}) {
    final counts = <String, int>{};
    final displayLabels = <String, String>{};

    bool isUsableToken(String token) {
      if (token.length < 2 || token.length > 26) return false;
      if (RegExp(r'^\d+$').hasMatch(token)) return false;
      final lower = token.toLowerCase();
      if (_stopAndPromoWords.contains(lower) || _ignoredTrendingTokens.contains(lower)) {
        return false;
      }
      return true;
    }

    // 1. Prefer explicit article tags first
    for (final article in _articles.values) {
      for (final tag in article.tags) {
        final clean = tag.replaceAll('#', '').trim();
        final formatted = clean.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
        if (!isUsableToken(formatted)) continue;
        final key = formatted.toLowerCase();
        counts[key] = (counts[key] ?? 0) + 3;
        displayLabels.putIfAbsent(key, () => '#$formatted');
      }

      // 2. Also mine strong headline terms from recent articles
      final words = article.title
          .split(RegExp(r'[^A-Za-z0-9]+'))
          .where((w) => w.length >= 4 && isUsableToken(w));
      for (final w in words) {
        final key = w.toLowerCase();
        counts[key] = (counts[key] ?? 0) + 1;
        final capitalized = '${w[0].toUpperCase()}${w.substring(1)}';
        displayLabels.putIfAbsent(key, () => '#$capitalized');
      }
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final result = <String>[];
    final singleMatchFallback = <String>[];
    for (final entry in sorted) {
      final tag = displayLabels[entry.key]!;
      final queryTerm = tag.replaceAll('#', '');
      final total = searchWithTotal(queryTerm, limit: 2).total;
      if (total >= 2) {
        result.add(tag);
        if (result.length >= limit) break;
      } else if (total == 1 && singleMatchFallback.length < limit) {
        singleMatchFallback.add(tag);
      }
    }

    for (final tag in singleMatchFallback) {
      if (result.length >= limit) break;
      result.add(tag);
    }

    return result;
  }

  List<StoryCluster> getClusters({int limit = 10}) {
    final list = _clusters.values.toList()
      ..sort((a, b) {
        // Prioritize rich editorial clusters (e.g., seeded primary dossier or multi-perspective news)
        final aIsFeatured = a.id == 'cluster_climate_2026' ? 1 : 0;
        final bIsFeatured = b.id == 'cluster_climate_2026' ? 1 : 0;
        if (aIsFeatured != bIsFeatured) return bIsFeatured.compareTo(aIsFeatured);
        final aScore = a.alternativePerspectives.length;
        final bScore = b.alternativePerspectives.length;
        if (aScore != bScore) return bScore.compareTo(aScore);
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return list.take(limit).toList();
  }

  StoryCluster? getClusterById(String id) => _clusters[id];

  void incrementViews(String articleId) {
    final resolvedId = _articles.containsKey(articleId)
        ? articleId
        : (_legacyIdAliases[articleId] ?? articleId);
    final art = _articles[resolvedId];
    if (art != null) {
      final updated = art.copyWith(viewCount: art.viewCount + 1);
      _articles[resolvedId] = updated;
      _persist([updated]);
    }
  }

  void incrementLikes(String articleId) {
    final resolvedId = _articles.containsKey(articleId)
        ? articleId
        : (_legacyIdAliases[articleId] ?? articleId);
    final art = _articles[resolvedId];
    if (art != null) {
      final updated = art.copyWith(likeCount: art.likeCount + 1);
      _articles[resolvedId] = updated;
      _persist([updated]);
    }
  }

  /// Returns an article by ID or slug. Full text is never scraped from the
  /// publisher's site: readers get the feed's excerpt plus a link to the
  /// original story.
  Future<Article?> getAndEnrichArticleById(String id) async =>
      getArticleById(id) ?? getArticleBySlug(id);

  /// Resolves a public permalink segment `<slug>-<id>`.
  Article? getArticleByPermalink(String slugAndId) {
    for (final a in _articles.values) {
      if (slugAndId == '${a.slug}-${a.id}' || slugAndId.endsWith('-${a.id}')) return a;
    }
    return getArticleById(slugAndId);
  }

  // ==========================================
  // COMMENTS MANAGEMENT
  // ==========================================

  /// Readers needed to hide a comment automatically, pending moderator review.
  static const reportsToHide = 3;

  /// Owner and moderation state per comment id (memory mirror of the DB).
  final Map<String, ({String? userId, bool hidden})> _commentMeta = {};
  final Map<String, Set<String>> _memoryReports = {};

  List<ArticleComment> _loadComments(String resolvedId) {
    var list = _comments[resolvedId];
    if (list == null && _db != null) {
      final fromDb = _db.getComments(resolvedId);
      _commentMeta.addAll(_db.getCommentMeta(resolvedId));
      if (fromDb.isNotEmpty) list = _comments[resolvedId] = fromDb;
    }
    return list ?? <ArticleComment>[];
  }

  /// Visible comments for an article. `isLiked` and `canDelete` are worked
  /// out for [viewerId]; moderators ([viewerIsModerator]) may delete any.
  List<ArticleComment> getComments(String articleId, {String? viewerId, bool viewerIsModerator = false}) {
    final resolvedId = _legacyIdAliases[articleId] ?? articleId;
    final source = _loadComments(resolvedId).where((c) => _commentMeta[c.id]?.hidden != true).toList();
    final liked = (viewerId != null && _db != null)
        ? _db.getLikedCommentIds(viewerId, source.map((c) => c.id))
        : (viewerId == null
            ? const <String>{}
            : {for (final c in source) if (_memoryLikes[c.id]?.contains(viewerId) ?? false) c.id});
    return [
      for (final c in source)
        c.copyWith(
          isLiked: liked.contains(c.id),
          canDelete: viewerIsModerator || (viewerId != null && _commentMeta[c.id]?.userId == viewerId),
        ),
    ];
  }

  ArticleComment addComment(
    String articleId, {
    required String author,
    required String avatarUrl,
    required String text,
    String? userId,
  }) {
    final resolvedId = _legacyIdAliases[articleId] ?? articleId;
    final list = _comments.putIfAbsent(resolvedId, () => _loadComments(resolvedId));
    final comment = ArticleComment(
      id: uniqueId('cmt'),
      articleId: resolvedId,
      author: author,
      avatarUrl: avatarUrl,
      text: text,
      timeAgo: 'Just now',
      createdAt: DateTime.now(),
      likes: 0,
      isLiked: false,
      canDelete: userId != null,
    );
    list.insert(0, comment);
    _commentMeta[comment.id] = (userId: userId, hidden: false);
    _db?.insertComment(comment, userId: userId);
    return comment;
  }

  /// Finds a comment by id, loading its article's comments if needed.
  ArticleComment? _findComment(String commentId) {
    for (final list in _comments.values) {
      for (final c in list) {
        if (c.id == commentId) return c;
      }
    }
    final articleId = _db?.getCommentArticleId(commentId);
    if (articleId == null) return null;
    for (final c in _comments.putIfAbsent(articleId, () => _loadComments(articleId))) {
      if (c.id == commentId) return c;
    }
    return null;
  }

  /// Most recent comment text by [userId], for duplicate detection.
  String? lastCommentTextBy(String userId, {Duration within = const Duration(minutes: 10)}) {
    final cutoff = DateTime.now().subtract(within);
    ArticleComment? latest;
    for (final list in _comments.values) {
      for (final c in list) {
        if (_commentMeta[c.id]?.userId != userId || c.createdAt.isBefore(cutoff)) continue;
        if (latest == null || c.createdAt.isAfter(latest.createdAt)) latest = c;
      }
    }
    return latest?.text;
  }

  /// Deletes a comment written by [userId] (or any comment for moderators).
  /// Returns false when it does not exist; throws [StateError] when the
  /// reader may not delete it.
  bool deleteComment(String commentId, {required String userId, bool isModerator = false}) {
    final target = _findComment(commentId);
    if (target == null) return false;
    if (!isModerator && _commentMeta[commentId]?.userId != userId) {
      throw StateError('not-owner');
    }
    _comments[target.articleId]?.removeWhere((c) => c.id == commentId);
    _commentMeta.remove(commentId);
    _memoryLikes.remove(commentId);
    _memoryReports.remove(commentId);
    _db?.deleteComment(commentId);
    return true;
  }

  /// Records [userId]'s report. Null when the comment does not exist;
  /// otherwise whether it is now hidden pending review.
  bool? reportComment(String commentId, {required String userId, required String reason}) {
    final target = _findComment(commentId);
    if (target == null) return null;
    final meta = _commentMeta[commentId];
    if (meta?.userId == userId) throw StateError('own-comment');
    final int reports;
    if (_db != null) {
      reports = _db.addCommentReport(commentId, userId, reason);
    } else {
      reports = (_memoryReports.putIfAbsent(commentId, () => <String>{})..add(userId)).length;
    }
    if (reports >= reportsToHide && meta?.hidden != true) {
      setCommentHidden(commentId, hidden: true);
    }
    return _commentMeta[commentId]?.hidden ?? false;
  }

  /// Moderator action: hide or restore a comment. Restoring clears reports.
  bool setCommentHidden(String commentId, {required bool hidden}) {
    if (_findComment(commentId) == null) return false;
    final meta = _commentMeta[commentId];
    _commentMeta[commentId] = (userId: meta?.userId, hidden: hidden);
    if (!hidden) _memoryReports.remove(commentId);
    _db?.setCommentHidden(commentId, hidden: hidden);
    return true;
  }

  /// Reported or hidden comments for moderators.
  List<Map<String, Object?>> moderationQueue() {
    if (_db != null) return _db.listModerationQueue();
    return [
      for (final list in _comments.values)
        for (final c in list)
          if ((_memoryReports[c.id]?.isNotEmpty ?? false) || (_commentMeta[c.id]?.hidden ?? false))
            {
              'id': c.id,
              'articleId': c.articleId,
              'author': c.author,
              'userId': _commentMeta[c.id]?.userId,
              'text': c.text,
              'createdAt': c.createdAt.toIso8601String(),
              'hidden': _commentMeta[c.id]?.hidden ?? false,
              'reports': _memoryReports[c.id]?.length ?? 0,
              'reasons': const <String>[],
            },
    ];
  }

  /// Toggles [userId]'s like on a comment. Returns null if it does not exist.
  ({bool isLiked, int likes})? toggleCommentLike(String commentId, {required String userId}) {
    final target = _findComment(commentId);
    if (target == null || _commentMeta[commentId]?.hidden == true) return null;

    final bool nowLiked;
    if (_db != null) {
      nowLiked = _db.toggleCommentLike(commentId, userId);
    } else {
      final likedBy = _memoryLikes.putIfAbsent(commentId, () => <String>{});
      nowLiked = !likedBy.remove(userId);
      if (nowLiked) likedBy.add(userId);
    }
    target.likes = (target.likes + (nowLiked ? 1 : -1)).clamp(0, 1 << 30);
    _db?.updateCommentLikes(commentId, target.likes);
    return (isLiked: nowLiked, likes: target.likes);
  }

  final Map<String, Set<String>> _memoryLikes = {};

  // ==========================================
  // SPONSORED ADS MANAGEMENT
  // ==========================================

  List<SponsoredAd> getSponsoredAds({
    AdPlacement? placement,
    String? category,
    AdFormat? format,
  }) {
    var list = _ads.values.where((ad) => ad.isActive).toList();

    if (placement != null) {
      list = list.where((ad) => ad.placement == placement).toList();
    }
    if (category != null && category.isNotEmpty && category != 'all') {
      list = list.where((ad) => ad.targetCategory == 'all' || ad.targetCategory == category).toList();
    }
    if (format != null) {
      list = list.where((ad) => ad.format == format).toList();
    }

    return list;
  }

  /// Review state per campaign: `pending`, `approved`, `rejected` or `paused`.
  final Map<String, ({String status, String? submittedBy})> _adReview = {};

  static const adReviewStatuses = {'pending', 'approved', 'rejected', 'paused'};

  SponsoredAd createSponsoredAd(SponsoredAd ad, {String? submittedBy}) {
    _ads[ad.id] = ad;
    final status = ad.isActive ? 'approved' : 'pending';
    _adReview[ad.id] = (status: status, submittedBy: submittedBy);
    _db?.upsertAd(ad);
    _db?.setAdReview(ad.id, status, submittedBy: submittedBy);
    return ad;
  }

  String adReviewStatus(String adId) =>
      _adReview[adId]?.status ?? ((_ads[adId]?.isActive ?? false) ? 'approved' : 'paused');

  /// Campaigns for moderators, optionally only those in [status].
  List<({SponsoredAd ad, String status, String? submittedBy})> adReviewQueue({String? status}) {
    final out = [
      for (final ad in _ads.values)
        (ad: ad, status: adReviewStatus(ad.id), submittedBy: _adReview[ad.id]?.submittedBy),
    ].where((e) => status == null || e.status == status).toList()
      ..sort((a, b) => b.ad.createdAt.compareTo(a.ad.createdAt));
    return out;
  }

  /// Campaigns submitted by [userId], newest first.
  List<({SponsoredAd ad, String status})> adsSubmittedBy(String userId) => [
        for (final e in adReviewQueue())
          if (e.submittedBy == userId) (ad: e.ad, status: e.status),
      ];

  /// Moderator decision. Only `approved` campaigns are served.
  SponsoredAd? reviewAd(String adId, String status) {
    if (!adReviewStatuses.contains(status) || _ads[adId] == null) return null;
    final updated = setAdActive(adId, isActive: status == 'approved');
    _adReview[adId] = (status: status, submittedBy: _adReview[adId]?.submittedBy);
    _db?.setAdReview(adId, status);
    return updated;
  }

  void recordAdClick(String adId) {
    final ad = _ads[adId];
    if (ad != null) {
      final updated = ad.copyWith(clicks: ad.clicks + 1);
      _ads[adId] = updated;
      _db?.upsertAd(updated);
    }
  }

  SponsoredAd? setAdActive(String adId, {required bool isActive}) {
    final ad = _ads[adId];
    if (ad == null) return null;
    final updated = ad.copyWith(isActive: isActive);
    _ads[adId] = updated;
    _db?.upsertAd(updated);
    final status = isActive ? 'approved' : (adReviewStatus(adId) == 'pending' ? 'pending' : 'paused');
    if (_adReview[adId]?.status != status) {
      _adReview[adId] = (status: status, submittedBy: _adReview[adId]?.submittedBy);
      _db?.setAdReview(adId, status);
    }
    return updated;
  }

  void recordAdImpression(String adId) {
    final ad = _ads[adId];
    if (ad != null) {
      final updated = ad.copyWith(impressions: ad.impressions + 1);
      _ads[adId] = updated;
      _db?.upsertAd(updated);
    }
  }

  // ==========================================
  // NOTIFICATIONS
  // ==========================================

  static String _timeAgo(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  /// Breaking-news alerts from the last 48 hours (plus development demo
  /// alerts). `isRead` reflects [readIds], the reader's own read state.
  List<AppNotification> getNotifications({Set<String> readIds = const {}, int limit = 20}) {
    final cutoff = DateTime.now().subtract(const Duration(hours: 48));
    final fromStories = getBreakingNews(limit: limit)
        .where((a) => a.publishedAt.isAfter(cutoff))
        .map((a) => AppNotification(
              id: 'brk-${a.id}',
              title: a.title,
              timeAgo: _timeAgo(a.publishedAt),
              isBreaking: true,
              articleId: a.id,
              createdAt: a.publishedAt,
            ));
    final all = [..._notifications, ...fromStories]..sort((x, y) => y.createdAt.compareTo(x.createdAt));
    return [
      for (final n in all.take(limit)) n.copyWith(isRead: readIds.contains(n.id)),
    ];
  }

  // ==========================================
  // FULL COVERAGE CLUSTERING
  // ==========================================

  bool _isShoppingOrDealTitle(String title) {
    final lower = title.toLowerCase();
    return lower.contains('black friday') ||
        lower.contains('cyber monday') ||
        lower.contains(' deals') ||
        lower.contains('best deal') ||
        lower.contains('% off') ||
        lower.contains('coupon');
  }

  /// Attaches [newArticle] to a Full Coverage cluster when another outlet
  /// covered the same story within three days. Returns the IDs of articles
  /// whose `clusterId` changed (so they can be persisted), or null.
  List<String>? _checkAndClusterArticle(Article newArticle) {
    if (_isShoppingOrDealTitle(newArticle.title)) return null;
    const window = Duration(days: 3);

    for (final existing in _articles.values) {
      if (existing.id == newArticle.id) continue;
      if (existing.publishedAt.difference(newArticle.publishedAt).abs() > window) continue;
      if (existing.source.id == newArticle.source.id) continue;
      if (_isShoppingOrDealTitle(existing.title)) continue;
      if (existing.category != newArticle.category &&
          !(const {'top', 'international', 'business', 'tech', 'science'}.contains(existing.category) &&
              const {'top', 'international', 'business', 'tech', 'science'}.contains(newArticle.category))) {
        continue;
      }

      final match = _calculateTitleMatch(existing.title, newArticle.title);
      if (match.sharedCount >= 3 && match.similarity >= 0.55) {
        final clusterId = existing.clusterId ?? 'cluster_${existing.id}';
        final existingCluster = _clusters[clusterId];

        if (existingCluster != null) {
          if (existingCluster.alternativePerspectives.length >= 4) continue;
          final alreadyHasSource = existingCluster.primaryArticle.source.id == newArticle.source.id ||
              existingCluster.alternativePerspectives.any((p) => p.source.id == newArticle.source.id);
          if (alreadyHasSource) continue;

          final updatedPerspectives = [...existingCluster.alternativePerspectives, newArticle];
          final updatedTimeline = _buildClusterTimeline(existingCluster.primaryArticle, updatedPerspectives);

          _clusters[clusterId] = StoryCluster(
            id: clusterId,
            topicHeadline: existingCluster.topicHeadline,
            category: existingCluster.category,
            primaryArticle: existingCluster.primaryArticle,
            alternativePerspectives: updatedPerspectives,
            timeline: updatedTimeline,
            updatedAt: newArticle.publishedAt.isAfter(existingCluster.updatedAt)
                ? newArticle.publishedAt
                : existingCluster.updatedAt,
          );
        } else {
          final perspectives = [newArticle];
          _clusters[clusterId] = StoryCluster(
            id: clusterId,
            topicHeadline: existing.title,
            category: existing.category,
            primaryArticle: existing,
            alternativePerspectives: perspectives,
            timeline: _buildClusterTimeline(existing, perspectives),
            updatedAt: newArticle.publishedAt.isAfter(existing.publishedAt)
                ? newArticle.publishedAt
                : existing.publishedAt,
          );
        }

        _articles[existing.id] = existing.copyWith(clusterId: clusterId);
        _articles[newArticle.id] = newArticle.copyWith(clusterId: clusterId);
        return [existing.id, newArticle.id];
      }
    }
    return null;
  }

  List<TimelineEvent> _buildClusterTimeline(Article primary, List<Article> perspectives) {
    final all = [primary, ...perspectives]
      ..sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
    return all.map((art) {
      return TimelineEvent(
        time: _formatEventTimestamp(art.publishedAt),
        title: art.title,
        summary: art.summary,
        sourceName: art.source.name,
      );
    }).toList();
  }

  String _formatEventTimestamp(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${months[local.month - 1]} ${local.day}, $hh:$mm';
  }

  ({double similarity, int sharedCount}) _calculateTitleMatch(String a, String b) {
    final wordsA = a
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((w) => w.length >= 4 && !_stopAndPromoWords.contains(w))
        .toSet();
    final wordsB = b
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((w) => w.length >= 4 && !_stopAndPromoWords.contains(w))
        .toSet();
    if (wordsA.isEmpty || wordsB.isEmpty) return (similarity: 0, sharedCount: 0);
    final intersection = wordsA.intersection(wordsB).length;
    final union = wordsA.union(wordsB).length;
    return (similarity: intersection / union, sharedCount: intersection);
  }

  // ==========================================
  // SEED DATA
  // ==========================================

  void _seedDefaultArticles() {
    // Fictional outlets for development demos. They must never be confused
    // with real publishers, so they use the reserved example.com domain.
    NewsSource demo(String id, String name) => NewsSource(
          id: 'demo-$id',
          name: name,
          slug: 'demo-$id',
          domain: demoDomain,
          iconUrl: 'https://ui-avatars.com/api/?background=111111&color=ffffff&name=${Uri.encodeComponent(name)}',
          isVerified: false,
        );
    final sampleSources = {
      'bbc': demo('bbc', 'World Desk (Demo)'),
      'reuters': demo('reuters', 'Newswire (Demo)'),
      'techcrunch': demo('techcrunch', 'Tech Desk (Demo)'),
      'espn': demo('espn', 'Sports Desk (Demo)'),
      'variety': demo('variety', 'Arts Desk (Demo)'),
      'bloomberg': demo('bloomberg', 'Markets Desk (Demo)'),
      'nature': demo('nature', 'Science Desk (Demo)'),
      'vogue': demo('vogue', 'Living Desk (Demo)'),
    };

    final now = DateTime.now();

    final seeds = [
      Article(
        id: 'seed-top-1',
        title: 'Global Climate Summit Concludes With Historic Accord on Renewable Energy',
        slug: 'global-climate-summit-concludes-with-historic-accord',
        summary: 'Delegates from 195 nations have agreed to ambitious clean energy transition targets in a landmark treaty mandating a 300% expansion in cross-border transmission lines by 2035.',
        content: 'Delegates from 195 nations have ratified an unprecedented binding treaty mandating a 300% expansion in cross-border clean energy transmission lines by 2035.\n\nThe agreement establishes a coordinated regulatory framework across continents, providing \$500 billion in annual public-private guarantees to rapidly deploy high-voltage direct current (HVDC) transmission corridors connecting continental solar, wind, and battery storage hubs.\n\nLeading economic institutes project this accord will generate over 12 million clean-technology jobs while synchronizing international power grids and slashing industrial carbon intensity.',
        originalUrl: 'https://example.com/demo/environment/summit-agreement-2026',
        imageUrl: 'https://images.unsplash.com/photo-1473341304170-971dccb5ac1e?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['reuters']!,
        category: 'top',
        tags: const ['ClimateAccord2026', 'RenewableEnergy', 'GlobalTreaty'],
        publishedAt: now.subtract(const Duration(minutes: 15)),
        readTimeMinutes: 4,
        isBreaking: true,
        country: 'United States',
        city: 'New York',
        viewCount: 1420,
        likeCount: 312,
      ),
      Article(
        id: 'seed-tech-1',
        title: 'Autonomous AI Agents Revolutionize Software Engineering Paradigms',
        slug: 'autonomous-ai-agents-revolutionize-software-engineering',
        summary: 'Next-generation reasoning models now orchestrate end-to-end full stack development pipelines autonomously.',
        content: 'Software development is experiencing its most significant architectural shift in four decades.\n\nEnterprise research labs have unveiled recursive multi-agent swarms capable of inspecting legacy codebases, refactoring monolithic architectures into verified microservices, and executing automated zero-trust security audits.\n\nEngineering teams report up to four-fold faster release cycles while human reviewers focus on system boundaries, reliability, and product design.',
        originalUrl: 'https://example.com/demo/2026/11/ai-agents-revolution/',
        imageUrl: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['techcrunch']!,
        category: 'tech',
        tags: const ['ArtificialIntelligence', 'AutonomousDev', 'SoftwareTech'],
        publishedAt: now.subtract(const Duration(minutes: 45)),
        readTimeMinutes: 3,
        viewCount: 2890,
        likeCount: 780,
      ),
      Article(
        id: 'seed-business-1',
        title: 'Global Central Banks Announce Coordinated Real-Time Digital Settlement Corridors',
        slug: 'global-central-banks-announce-coordinated-real-time-digital-settlement',
        summary: 'A new multi-lateral atomic settlement network promises instant cross-border liquidity without intermediate clearing fees.',
        content: 'Central banking authorities across major financial centers unveiled a unified real-time cross-border settlement corridor today.\n\nThe multi-lateral network compresses multi-day correspondent banking transfers into sub-second atomic settlements, eliminating trapped liquidity and reducing foreign exchange friction for institutional treasuries.',
        originalUrl: 'https://example.com/demo/markets/settlement-corridors-2026',
        imageUrl: 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['bloomberg']!,
        category: 'business',
        tags: const ['Finance', 'CentralBanks', 'DigitalCorridors'],
        publishedAt: now.subtract(const Duration(hours: 1, minutes: 10)),
        readTimeMinutes: 3,
        viewCount: 3820,
        likeCount: 640,
      ),
      Article(
        id: 'seed-science-1',
        title: 'Breakthrough Quantum Annealing Processor Achieves Practical Materials Simulation',
        slug: 'breakthrough-quantum-annealing-processor-materials-simulation',
        summary: 'Physicists simulate complex room-temperature superconducting crystal lattices for the first time with high precision.',
        content: 'Physicists operating next-generation fault-tolerant quantum processors have demonstrated high-precision simulations of superconducting crystal lattices.\n\nBy combining active syndrome decoding with cryogenically stabilized qubit arrays, researchers modeled molecular catalyst interactions that previously exceeded classical supercomputer memory limits.',
        originalUrl: 'https://example.com/demo/articles/quantum-materials-2026',
        imageUrl: 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['nature']!,
        category: 'science',
        tags: const ['QuantumComputing', 'Superconductivity', 'MaterialsScience'],
        publishedAt: now.subtract(const Duration(hours: 2)),
        readTimeMinutes: 5,
        viewCount: 4210,
        likeCount: 1104,
      ),
      Article(
        id: 'seed-sports-1',
        title: 'Champions League Thriller: Dramatic 94th Minute Stunner Secures Quarter-Finals',
        slug: 'champions-league-thriller-dramatic-94th-minute-stunner',
        summary: 'A breathtaking counter-attack in stoppage time delivered one of the greatest comebacks in modern football history.',
        content: 'In an unforgettable European football night, a 94th-minute stoppage-time volley sealed an extraordinary second-half turnaround and booked a coveted berth in the semi-final draw.\n\nTrailing by two goals on aggregate with five minutes left, the visiting squad pressed high and capitalized on a sweeping counter-attack that sent traveling supporters into raptures.',
        originalUrl: 'https://example.com/demo/soccer/story/_/id/champions-league-thriller',
        imageUrl: 'https://images.unsplash.com/photo-1508098682722-e99c43a406b2?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['espn']!,
        category: 'sports',
        tags: const ['ChampionsLeague', 'Football', 'Sports'],
        publishedAt: now.subtract(const Duration(hours: 2, minutes: 30)),
        readTimeMinutes: 3,
        viewCount: 5120,
        likeCount: 1205,
      ),
      Article(
        id: 'seed-ent-1',
        title: 'Blockbuster Sci-Fi Epic Breaks Global Box Office Records in Opening Weekend',
        slug: 'blockbuster-sci-fi-epic-breaks-global-box-office',
        summary: 'Director hailed for pioneering holographic visual effects that mesmerized cinema audiences worldwide.',
        content: 'Audiences flocked to premier large-format cinemas across North America, Europe, and Asia this weekend, propelling the visionary sci-fi odyssey past \$400 million globally.\n\nCritics praised the production’s blend of tactile practical miniatures, sweeping orchestral scoring, and spatial audio engineering.',
        originalUrl: 'https://example.com/demo/film/box-office-record-2026',
        imageUrl: 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['variety']!,
        category: 'entertainment',
        tags: const ['HoloCinema', 'Movies', 'Entertainment'],
        publishedAt: now.subtract(const Duration(hours: 3)),
        readTimeMinutes: 2,
        viewCount: 3410,
        likeCount: 890,
      ),
      Article(
        id: 'seed-local-1',
        title: 'Metropolitan Transit Authority Completes High-Speed Cross-Town Rail Interconnect',
        slug: 'metropolitan-transit-authority-completes-high-speed-rail',
        summary: 'The infrastructure project cuts commuter transit times across the New York metropolitan corridor by forty percent.',
        content: 'New York city planners and regional transit authorities celebrated the ribbon-cutting of the cross-town high-speed express interconnect today.\n\nFeaturing zero-emission rolling stock and universal contactless fare gates, the corridor is projected to cut peak commuter travel times by forty percent across Manhattan and outer-borough hubs.',
        originalUrl: 'https://example.com/demo/news/local-transit-2026',
        imageUrl: 'https://images.unsplash.com/photo-1517649763962-0c623266ddc0?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['bbc']!,
        category: 'local',
        city: 'New York',
        country: 'United States',
        tags: const ['New York', 'Transit', 'Infrastructure'],
        publishedAt: now.subtract(const Duration(hours: 4)),
        readTimeMinutes: 3,
        viewCount: 1840,
        likeCount: 420,
      ),
      Article(
        id: 'seed-local-london',
        title: 'Thames Clean Energy Corridor Initiates First Hydro-Turbine Array Beneath Tower Bridge',
        slug: 'thames-clean-energy-hydro-turbine-tower-bridge',
        summary: 'Sub-surface tidal power generators begin feeding clean electrical power directly into the London Underground network.',
        content: 'In a fusion of centuries-old maritime engineering and zero-emission technology, underwater tidal turbines anchored in the Thames now supply steady baseload electricity for London’s Underground stations.\n\nTransport for London engineers confirmed the array already powers three central interchange hubs during peak morning demand.',
        originalUrl: 'https://example.com/demo/news/uk-england-london-thames-hydro',
        imageUrl: 'https://images.unsplash.com/photo-1513635269975-59663e0ac1ad?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['bbc']!,
        category: 'local',
        city: 'London',
        country: 'UK',
        tags: const ['London', 'CleanEnergy', 'Thames'],
        publishedAt: now.subtract(const Duration(hours: 3)),
        readTimeMinutes: 3,
        viewCount: 2140,
        likeCount: 510,
      ),
      Article(
        id: 'seed-local-tokyo',
        title: 'Tokyo Unveils Multi-Level Vertical Forest District in Shibuya',
        slug: 'tokyo-vertical-forest-district-shibuya',
        summary: 'Biophilic towers incorporate over 250,000 indigenous trees, cooling local Shibuya street temperatures by 4 degrees.',
        content: 'Shibuya’s newest skyline district blends hyper-dense urban architecture with lush mountainous biodiversity.\n\nAutomated misting arrays, rainwater retention terraces, and elevated pedestrian sky-bridges create a climate-resilient model for Tokyo neighborhoods.',
        originalUrl: 'https://example.com/demo/world/asia-pacific/tokyo-shibuya-vertical-forest',
        imageUrl: 'https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['reuters']!,
        category: 'local',
        city: 'Tokyo',
        country: 'Japan',
        tags: const ['Tokyo', 'Architecture', 'UrbanGreen'],
        publishedAt: now.subtract(const Duration(hours: 4)),
        readTimeMinutes: 4,
        viewCount: 2480,
        likeCount: 620,
      ),
      Article(
        id: 'seed-local-lagos',
        title: 'Lagos Tech Ecosystem Celebrates Launch of West Africa’s Largest Undersea Fiber Hub',
        slug: 'lagos-undersea-fiber-landing-hub-launched',
        summary: 'New high-capacity subsea terminal in Lekki multiplies regional cloud bandwidth tenfold, accelerating Lagos fintech innovation.',
        content: 'Founders, cloud architects, and state officials gathered at the Lekki Free Trade Zone in Lagos for the commissioning of the next-generation trans-Atlantic subsea fiber landing hub.\n\nThe facility lowers latency across West African enterprise networks and expands local data center capacity for Lagos’s rapidly growing fintech and engineering ecosystem.',
        originalUrl: 'https://example.com/demo/2026/11/lagos-undersea-fiber-hub/',
        imageUrl: 'https://images.unsplash.com/photo-1542296332-2e4473faf563?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['techcrunch']!,
        category: 'local',
        city: 'Lagos',
        country: 'Nigeria',
        tags: const ['Lagos', 'Nigeria', 'Fintech', 'Infrastructure'],
        publishedAt: now.subtract(const Duration(hours: 2)),
        readTimeMinutes: 3,
        viewCount: 2950,
        likeCount: 740,
      ),
      Article(
        id: 'seed-local-paris',
        title: 'Seine Swimming Program Expands Permanent Public Waterways Along Latin Quarter',
        slug: 'paris-seine-swimming-latin-quarter',
        summary: 'Following historic ecological restoration, Paris opens four permanent riverside swimming basins for public recreation.',
        content: 'Parisians celebrated today as newly monitored stretches of the Seine along the Latin Quarter opened with floating sun decks, botanical water-filtration gardens, and riverside cultural pavilions.',
        originalUrl: 'https://example.com/demo/article/paris-seine-waterways',
        imageUrl: 'https://images.unsplash.com/photo-1502602898657-3e91760cbb34?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['vogue']!,
        category: 'local',
        city: 'Paris',
        country: 'France',
        tags: const ['Paris', 'Seine', 'Ecology'],
        publishedAt: now.subtract(const Duration(hours: 5)),
        readTimeMinutes: 2,
        viewCount: 1920,
        likeCount: 480,
      ),
      Article(
        id: 'seed-local-sf',
        title: 'San Francisco Waterfront Greenway Connects Presidio with Mission Bay in 10-Mile Park',
        slug: 'sf-waterfront-greenway-presidio-mission-bay',
        summary: 'Continuous San Francisco waterfront promenade features protected bicycle corridors, public art, and restored wetlands.',
        content: 'The completion of the Embarcadero green corridor unites the northern and southern edges of San Francisco into a continuous 10-mile coastal park with protected cycling lanes and restored bayfront marshland.',
        originalUrl: 'https://example.com/demo/world/us/san-francisco-waterfront-greenway',
        imageUrl: 'https://images.unsplash.com/photo-1501594907352-04cda38ebc29?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['reuters']!,
        category: 'local',
        city: 'San Francisco',
        country: 'US',
        tags: const ['San Francisco', 'Parks', 'BayArea'],
        publishedAt: now.subtract(const Duration(hours: 6)),
        readTimeMinutes: 3,
        viewCount: 1760,
        likeCount: 390,
      ),
      Article(
        id: 'art-tech-2',
        title: 'Commercial Fault-Tolerant Quantum Processor Achieves Real-Time Error Correction',
        slug: 'commercial-fault-tolerant-quantum-processor',
        summary: 'Physicists demonstrate 10,000 logical qubits operating under active syndrome decoding, solving complex molecular simulation challenges in seconds.',
        content: 'The long-standing holy grail of quantum physics—fault-tolerant active error correction—has officially crossed into commercial viability.\n\nThe breakthrough paves the way for catalyst discovery and next-generation battery chemistries previously impossible to model on classical supercomputers.',
        originalUrl: 'https://example.com/demo/articles/fault-tolerant-quantum-milestone',
        imageUrl: 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['nature']!,
        category: 'tech',
        tags: const ['Quantum', 'Hardware', 'Physics'],
        publishedAt: now.subtract(const Duration(hours: 2, minutes: 15)),
        readTimeMinutes: 5,
        viewCount: 9400,
        likeCount: 2100,
      ),
      Article(
        id: 'art-food-1',
        title: 'The Fermentation Renaissance: How Ancient Techniques are Reimagining Fine Dining',
        slug: 'fermentation-renaissance-reimagining-fine-dining',
        summary: 'Master chefs worldwide are embracing centuries-old koji, garum, and wild lacto-fermentation to unlock unprecedented umami depths.',
        content: 'In Michelin-starred kitchens from Tokyo to Copenhagen and San Francisco, the newest revolution isn’t molecular foam—it is centuries-old microbial craft.\n\nChefs are building custom fermentation chambers yielding intensely complex, savory culinary experiences.',
        originalUrl: 'https://example.com/demo/article/fermentation-trends-2026',
        imageUrl: 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['vogue']!,
        category: 'food',
        tags: const ['Food', 'FineDining', 'Culinary'],
        publishedAt: now.subtract(const Duration(hours: 6, minutes: 30)),
        readTimeMinutes: 3,
        viewCount: 7800,
        likeCount: 1950,
      ),
      Article(
        id: 'art-life-1',
        title: 'Architectural Biophilia: Why Living Spaces Designed Around Circadian Light Transform Health',
        slug: 'architectural-biophilia-circadian-light',
        summary: 'New clinical studies demonstrate a 40% reduction in chronic stress markers for residents living in homes with dynamic spectral sunlighting.',
        content: 'Modern urban design is experiencing an overdue transformation toward biophilic living.\n\nBy integrating living green walls, natural cross-ventilation corridors, and full-spectrum circadian glass, homes are evolving into restorative sanctuaries.',
        originalUrl: 'https://example.com/demo/lifestyle/biophilic-home-design-2026',
        imageUrl: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['vogue']!,
        category: 'lifestyle',
        tags: const ['Design', 'Wellness', 'Architecture'],
        publishedAt: now.subtract(const Duration(hours: 7)),
        readTimeMinutes: 3,
        viewCount: 11200,
        likeCount: 2900,
      ),
      Article(
        id: 'art-gist-1',
        title: 'Viral Wholesome Moment: City Chorus Unites Commuters in Spontaneous Subway Harmony',
        slug: 'city-chorus-unites-commuters-subway-harmony',
        summary: 'A 20-second acoustic performance during evening rush hour has captured over 85 million views across social platforms.',
        content: 'A spontaneous acapella arrangement echoing through a bustling train concourse brought thousands of hurried commuters to an enchanted standstill, reminding the internet of the shared joy in unexpected communal art.',
        originalUrl: 'https://example.com/demo/news/viral-subway-harmony',
        imageUrl: 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?auto=format&fit=crop&w=800&q=80',
        source: sampleSources['bbc']!,
        category: 'gists',
        tags: const ['Viral', 'Music', 'Community'],
        publishedAt: now.subtract(const Duration(hours: 8)),
        readTimeMinutes: 2,
        viewCount: 45600,
        likeCount: 14200,
      ),
    ];

    for (final s in seeds) {
      _articles[s.id] = s;
      _demoIds.add(s.id);
    }

    // Seed default story cluster
    _clusters['cluster_climate_2026'] = StoryCluster(
      id: 'cluster_climate_2026',
      topicHeadline: 'Global Climate Summit 2026: Historic Renewable Energy Treaty',
      category: 'top',
      primaryArticle: seeds[0],
      alternativePerspectives: [
        Article(
          id: 'cluster-alt-1',
          title: 'European Union Pledges €150 Billion for Clean Energy Interconnects with MENA Region',
          slug: 'eu-pledges-150-billion-clean-energy-interconnects',
          summary: 'The investment will fund high-voltage direct-current submarine cables connecting solar arrays in North Africa to European grids.',
          originalUrl: 'https://example.com/demo/news/world-europe-energy-plan',
          source: sampleSources['bbc']!,
          category: 'top',
          publishedAt: now.subtract(const Duration(minutes: 40)),
          readTimeMinutes: 3,
        ),
        Article(
          id: 'cluster-alt-2',
          title: 'Energy Commodities React: Solar Grid Expansion Mandate Strains Copper Supply Chains',
          slug: 'energy-commodities-react-solar-grid-expansion-mandate',
          summary: 'Global copper futures jump 4.2% following the announcement of international transmission grid targets.',
          originalUrl: 'https://example.com/demo/markets/commodities/copper-surge',
          source: sampleSources['bloomberg']!,
          category: 'business',
          publishedAt: now.subtract(const Duration(minutes: 55)),
          readTimeMinutes: 4,
        ),
        Article(
          id: 'cluster-alt-3',
          title: 'African Union Commission Welcomes Energy Deal: Calls for Just Transition Financing',
          slug: 'african-union-commission-welcomes-energy-deal',
          summary: 'Ministers emphasize the need for technology transfers and local manufacturing hubs alongside grid expansion.',
          originalUrl: 'https://example.com/demo/world/africa/au-energy-statement',
          source: sampleSources['reuters']!,
          category: 'international',
          publishedAt: now.subtract(const Duration(hours: 1, minutes: 20)),
          readTimeMinutes: 3,
        ),
      ],
      timeline: const [
        TimelineEvent(
          time: '07:30 EST',
          title: 'Draft Declaration Finalized',
          summary: 'Working groups reach agreement on transmission grid targets.',
          sourceName: 'Newswire (Demo)',
        ),
        TimelineEvent(
          time: '09:15 EST',
          title: 'Formal Plenary Ratification',
          summary: '195 nation delegates formally sign the binding energy accord.',
          sourceName: 'World Desk (Demo)',
        ),
        TimelineEvent(
          time: '11:00 EST',
          title: 'Market Reaction & Commitments',
          summary: 'Financial institutions pledge \$450B in matching transition credit.',
          sourceName: 'Markets Desk (Demo)',
        ),
      ],
      updatedAt: now,
    );

    // Also ensure cluster alternative articles are resolvable by ID if clicked
    for (final alt in _clusters['cluster_climate_2026']!.alternativePerspectives) {
      _articles[alt.id] = alt;
      _demoIds.add(alt.id);
    }
  }

  void _seedDefaultComments() {
    if (_db != null && _db.getCommentCount() > 0) {
      final dbDefault = _db.getComments('default');
      if (dbDefault.isNotEmpty) {
        _comments['default'] = dbDefault;
      }
      final dbSeedTop = _db.getComments('seed-top-1');
      if (dbSeedTop.isNotEmpty) {
        _comments['seed-top-1'] = dbSeedTop;
      }
      return;
    }

    final climateComments = [
      ArticleComment(
        id: 'cmt-1',
        articleId: 'seed-top-1',
        author: 'Dr. Evelyn Vance',
        avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=100&h=100&fit=crop',
        text: 'The transmission line provisions are the critical breakthrough here. Generation has outpaced interconnect capacity for a decade — this treaty directly addresses the true bottleneck.',
        timeAgo: '18m ago',
        likes: 24,
      ),
      ArticleComment(
        id: 'cmt-2',
        articleId: 'seed-top-1',
        author: 'Marcus Sterling',
        avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=100&h=100&fit=crop',
        text: 'Watching the commodity markets react to this in real time. Copper and aluminum suppliers will need to ramp up extraction drastically to fulfill these 2035 targets.',
        timeAgo: '34m ago',
        likes: 15,
      ),
      ArticleComment(
        id: 'cmt-3',
        articleId: 'seed-top-1',
        author: 'Sofia Chen',
        avatarUrl: 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=100&h=100&fit=crop',
        text: 'Excellent dispatch. The corroboration across European and African perspectives highlights the diplomatic compromise achieved.',
        timeAgo: '1h ago',
        likes: 9,
      ),
    ];
    _comments['seed-top-1'] = climateComments;
    _comments['default'] = climateComments;
    for (final c in climateComments) {
      _db?.insertComment(c);
    }

    final techComments = [
      ArticleComment(
        id: 'cmt-tech-1',
        articleId: 'seed-tech-1',
        author: 'Devon Patel',
        avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=100&h=100&fit=crop',
        text: 'Automated test generation and architecture verification are where multi-agent workflows deliver real reliability gains in production.',
        timeAgo: '28m ago',
        likes: 14,
      ),
    ];
    _comments['seed-tech-1'] = techComments;
    for (final c in techComments) {
      _db?.insertComment(c);
    }
  }

  void _loadAds({required bool seedDemo}) {
    if (_db != null) {
      for (final ad in _db.getAds()) {
        // Demo campaigns stored by older builds are dropped in production.
        if (_legacyDemoAdIds.contains(ad.id)) continue;
        if (!seedDemo && ad.id.startsWith('ad-demo-')) continue;
        _ads[ad.id] = ad;
      }
      for (final e in _db.getAdReviews().entries) {
        final status = e.value.status;
        if (status != null && _ads.containsKey(e.key)) {
          _adReview[e.key] = (status: status, submittedBy: e.value.submittedBy);
        }
      }
    }
    if (seedDemo && !_ads.keys.any((id) => id.startsWith('ad-demo-'))) _seedDemoAds();
  }

  /// Sample campaigns from older builds that used real brands.
  static const _legacyDemoAdIds = {'ad-google-1', 'ad-native-1', 'ad-sidebar-1'};

  void _seedDemoAds() {
    final now = DateTime.now();
    final sampleAds = [
      SponsoredAd(
        id: 'ad-demo-1',
        title: 'Sample Cloud Platform — Enterprise Models at Scale (Demo Ad)',
        description: 'Deploy fine-tuned enterprise models on global infrastructure with zero maintenance overhead.',
        sponsorName: 'Sample Cloud Co. (Demo)',
        sponsorLogoUrl: null,
        imageUrl: 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?w=1200&h=400&fit=crop',
        targetUrl: 'https://example.com/demo-ad',
        callToAction: 'START FREE TRIAL',
        placement: AdPlacement.leaderboardBanner,
        format: AdFormat.googleAdSense,
        targetCategory: 'all',
        dailyBudget: 150.0,
        impressions: 0,
        clicks: 0,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      SponsoredAd(
        id: 'ad-demo-2',
        title: 'The Modern Ledger: Automating Cross-Border Enterprise Reconciliation',
        description: 'Discover how institutional finance leaders cut treasury overhead by seventy percent with automated settlement.',
        sponsorName: 'Sample Ledger Co. (Demo)',
        sponsorLogoUrl: null,
        imageUrl: 'https://images.unsplash.com/photo-1559526324-4b87b5e36e44?w=800&h=400&fit=crop',
        targetUrl: 'https://example.com/demo-ad',
        callToAction: 'READ SPECIAL REPORT',
        placement: AdPlacement.inFeedNative,
        format: AdFormat.sponsoredStory,
        targetCategory: 'business',
        dailyBudget: 100.0,
        impressions: 0,
        clicks: 0,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      SponsoredAd(
        id: 'ad-demo-3',
        title: 'Terminal Pro: Institutional Market Intelligence & News Telemetry',
        description: 'Sub-second real-time quotes, global trade alerts, and breaking news terminal access.',
        sponsorName: 'Sample Terminal Co. (Demo)',
        sponsorLogoUrl: null,
        imageUrl: 'https://images.unsplash.com/photo-1642543492481-44e81e3914a7?w=600&h=400&fit=crop',
        targetUrl: 'https://example.com/demo-ad',
        callToAction: 'REQUEST ACCESS',
        placement: AdPlacement.sidebarRectangle,
        format: AdFormat.sponsoredStory,
        targetCategory: 'all',
        dailyBudget: 80.0,
        impressions: 0,
        clicks: 0,
        createdAt: now.subtract(const Duration(hours: 12)),
      ),
    ];

    for (final ad in sampleAds) {
      _ads[ad.id] = ad;
      _db?.upsertAd(ad);
    }
  }

  void _seedDefaultNotifications() {
    final now = DateTime.now();
    _notifications.addAll([
      AppNotification(
        id: 'notif-1',
        title: 'SPECIAL DISPATCH: Global Climate Summit Ratifies Energy Accord',
        timeAgo: '15m ago',
        isBreaking: true,
        articleId: 'seed-top-1',
        createdAt: now.subtract(const Duration(minutes: 15)),
      ),
      AppNotification(
        id: 'notif-2',
        title: 'TECH ALERT: Quantum Annealing Simulation Breakthrough',
        timeAgo: '2h ago',
        isBreaking: false,
        articleId: 'seed-science-1',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      AppNotification(
        id: 'notif-3',
        title: 'FINANCIAL NOTICE: Multi-Lateral Settlement Corridors Approved',
        timeAgo: '3h ago',
        isBreaking: false,
        articleId: 'seed-business-1',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
    ]);
  }
}

class _SearchDoc {
  _SearchDoc._(this.title, this.summary, this.category, this.subcategory, this.source, this.tags)
      : haystack = '$title $summary $category $subcategory ${tags.join(' ')} $source',
        compact = '$title $summary $category $subcategory ${tags.join(' ')}'.replaceAll(RegExp('[^a-z0-9]'), '');

  factory _SearchDoc.of(Article a, String categoryTerms) => _SearchDoc._(
        a.title.toLowerCase(),
        a.summary.toLowerCase(),
        categoryTerms,
        (a.subcategory ?? '').toLowerCase(),
        a.source.name.toLowerCase(),
        a.tags.map((t) => t.toLowerCase()).toList(),
      );

  final String title;
  final String summary;
  final String category;
  final String subcategory;
  final String source;
  final List<String> tags;
  final String haystack;
  final String compact;
}

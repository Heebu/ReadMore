import 'package:backend/src/auth/auth_service.dart';
import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/news/comment_filter.dart';
import 'package:backend/src/news/news_repository.dart';
import 'package:backend/src/news/recommendation_engine.dart';
import 'package:backend/src/news/rss_parser.dart';
import 'package:backend/src/seo/page_renderer.dart';
import 'package:backend/src/seo/seo_service.dart';
import 'package:backend/src/storage/database_service.dart';
import 'package:backend/src/user/engagement_service.dart';
import 'package:backend/src/widgets/widget_service.dart';

/// Central dependency container providing shared services across Dart Frog routes
class AppContainer {
  AppContainer._({
    required this.config,
    required this.db,
    required this.authService,
    required this.newsRepository,
    required this.engagementService,
    required this.recommendationEngine,
    required this.widgetService,
    required this.seoService,
    required this.pageRenderer,
    required this.commentFilter,
  });

  /// Builds the container. Configuration comes from the environment unless
  /// [config] is given; set [startPolling] to false in tests.
  factory AppContainer.create({
    AppConfig? config,
    DatabaseService? db,
    bool startPolling = true,
    WidgetService? widgetService,
  }) {
    if (_instance != null && config == null && db == null) return _instance!;

    final cfg = config ?? AppConfig.fromEnvironment();
    final database = db ?? DatabaseService.open();
    final authService = AuthService(
      db: database,
      jwtSecret: cfg.jwtSecret,
      googleClientId: cfg.googleClientId,
      allowDemoGoogleLogin: cfg.isDevelopment && cfg.googleClientId == null,
      seedDemoUser: cfg.seedDemoContent,
      passwordIterations: cfg.passwordIterations,
    );
    final newsRepository = NewsRepository(
      parser: RssParser(),
      db: database,
      seedDemoContent: cfg.seedDemoContent,
    );
    final engagementService = EngagementService(
      newsRepo: newsRepository,
      db: database,
      authService: authService,
    );
    final recommendationEngine = RecommendationEngine(
      newsRepo: newsRepository,
      engagementService: engagementService,
    );
    final seoService = SeoService(
      newsRepo: newsRepository,
      baseUrl: cfg.publicBaseUrl,
      siteName: cfg.siteName,
      logoUrl: cfg.logoUrl,
    );

    // Demo bookmarks for the demo account (development only).
    if (cfg.seedDemoContent) {
      final demoUser = authService.getUserByEmail(AuthService.demoEmail);
      if (demoUser != null &&
          engagementService.getSavedArticles(userId: demoUser.id, isReadLater: false).isEmpty) {
        engagementService.saveArticle(userId: demoUser.id, articleId: 'seed-top-1');
        engagementService.saveArticle(userId: demoUser.id, articleId: 'seed-tech-1');
        engagementService.saveArticle(userId: demoUser.id, articleId: 'seed-business-1');
        engagementService.saveArticle(userId: demoUser.id, articleId: 'seed-science-1', isReadLater: true);
      }
    }

    if (startPolling) {
      newsRepository.startAutoPolling(interval: const Duration(minutes: 15));
    }

    return _instance = AppContainer._(
      config: cfg,
      db: database,
      authService: authService,
      newsRepository: newsRepository,
      engagementService: engagementService,
      recommendationEngine: recommendationEngine,
      widgetService: widgetService ?? WidgetService(finnhubApiKey: cfg.finnhubApiKey),
      seoService: seoService,
      pageRenderer: PageRenderer(seo: seoService, newsRepo: newsRepository, config: cfg),
      commentFilter: CommentFilter(blocklist: cfg.commentBlocklist),
    );
  }

  static AppContainer? _instance;

  final AppConfig config;
  final DatabaseService db;
  final AuthService authService;
  final NewsRepository newsRepository;
  final EngagementService engagementService;
  final RecommendationEngine recommendationEngine;
  final WidgetService widgetService;
  final SeoService seoService;
  final PageRenderer pageRenderer;
  final CommentFilter commentFilter;

  static AppContainer get instance => _instance ?? AppContainer.create();

  /// Test hook: replace the shared instance.
  static set instance(AppContainer value) => _instance = value;
}

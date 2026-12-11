import 'dart:convert';
import 'dart:io';

import 'package:backend/backend.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:news_models/news_models.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';

Article _article(
  String id, {
  String title = 'A headline',
  String category = 'tech',
  Duration age = const Duration(hours: 1),
  NewsSource source = const NewsSource(
    id: 'techcrunch',
    name: 'TechCrunch',
    slug: 'techcrunch',
    domain: 'techcrunch.com',
  ),
}) =>
    Article(
      id: id,
      title: title,
      slug: title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-'),
      summary: 'Summary of $title',
      originalUrl: 'https://${source.domain}/$id',
      source: source,
      category: category,
      publishedAt: DateTime.now().subtract(age),
      readTimeMinutes: 2,
    );

http.Client _googleTokenInfo(Map<String, Object> claims) =>
    MockClient((req) async => http.Response(jsonEncode(claims), 200));

String sha256Hex(String input) => sha256.convert(utf8.encode(input)).toString();

void main() {
  group('Configuration', () {
    test('production refuses to start without a strong JWT secret', () {
      expect(() => AppConfig.fromEnvironment({}), throwsA(isA<ConfigurationException>()));
      expect(
        () => AppConfig.fromEnvironment({'READMORE_JWT_SECRET': 'short', 'READMORE_PUBLIC_URL': 'https://x.test'}),
        throwsA(isA<ConfigurationException>()),
      );
    });

    test('production with secret and URL disables every demo convenience', () {
      final c = AppConfig.fromEnvironment({
        'READMORE_JWT_SECRET': 'x' * 40,
        'READMORE_PUBLIC_URL': 'https://readmore.news/',
      });
      expect(c.isProduction, isTrue);
      expect(c.publicBaseUrl, 'https://readmore.news');
      expect(c.seedDemoContent, isFalse);
      expect(c.exposeResetCodes, isFalse);
      expect(c.allowUnpaidUpgrades, isFalse);
    });

    test('development mode must be explicit', () {
      final c = AppConfig.fromEnvironment({'READMORE_ENV': 'development'});
      expect(c.isDevelopment, isTrue);
      expect(c.seedDemoContent, isTrue);
    });
  });

  group('Google sign-in', () {
    test('rejects a request without an ID token outside demo mode', () async {
      final auth = AuthService(passwordIterations: 1000);
      await expectLater(
        auth.verifyAndLoginWithGoogle(email: 'victim@example.com'),
        throwsA(isA<AuthException>().having((e) => e.statusCode, 'status', 401)),
      );
      expect(auth.getUserByEmail('victim@example.com'), isNull);
    });

    test('is unavailable when no client ID is configured', () async {
      final auth = AuthService(passwordIterations: 1000);
      await expectLater(
        auth.verifyAndLoginWithGoogle(idToken: 'tok'),
        throwsA(isA<AuthException>().having((e) => e.statusCode, 'status', 503)),
      );
    });

    test('rejects tokens issued for another app', () async {
      final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      final auth = AuthService(
        passwordIterations: 1000,
        googleClientId: 'ours.apps.googleusercontent.com',
        httpClient: _googleTokenInfo({
          'aud': 'someone-else.apps.googleusercontent.com',
          'iss': 'accounts.google.com',
          'exp': '$exp',
          'email': 'a@example.com',
          'email_verified': 'true',
        }),
      );
      await expectLater(auth.verifyAndLoginWithGoogle(idToken: 'tok'), throwsA(isA<AuthException>()));
    });

    test('accepts a verified token and ignores client-supplied identity', () async {
      final exp = DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      final auth = AuthService(
        passwordIterations: 1000,
        googleClientId: 'ours.apps.googleusercontent.com',
        httpClient: _googleTokenInfo({
          'aud': 'ours.apps.googleusercontent.com',
          'iss': 'https://accounts.google.com',
          'exp': '$exp',
          'email': 'real@example.com',
          'email_verified': 'true',
          'name': 'Real Person',
        }),
      );
      final r = await auth.verifyAndLoginWithGoogle(idToken: 'tok', email: 'victim@example.com');
      expect(r.verifiedByGoogle, isTrue);
      expect(r.user.email, 'real@example.com');
      expect(auth.getUserByEmail('victim@example.com'), isNull);
    });
  });

  group('Passwords, reset codes and tokens', () {
    test('passwords are stored with PBKDF2 and legacy hashes are upgraded on login', () async {
      final db = DatabaseService.inMemory();
      final auth = AuthService(db: db, passwordIterations: 1000);
      final user = await auth.register(email: 'p@example.com', password: 'Correct horse 1', displayName: 'P');
      expect(db.getUserRecordById(user.id)!.passwordHash, startsWith(r'pbkdf2_sha256$1000$'));

      // Simulate an account created by an older build (salted SHA-256).
      const salt = 'legacysalt';
      final legacy = '${sha256Hex('$salt:Old password 1:$salt')}\$$salt';
      db.rehashPassword(user.id, legacy);
      await auth.login(email: 'p@example.com', password: 'Old password 1');
      expect(db.getUserRecordById(user.id)!.passwordHash, startsWith(r'pbkdf2_sha256$'));
    });

    test('short passwords are rejected', () async {
      final auth = AuthService(passwordIterations: 1000);
      await expectLater(
        auth.register(email: 's@example.com', password: 'short', displayName: 'S'),
        throwsA(isA<AuthException>()),
      );
    });

    test('reset codes do not reveal accounts and are revoked after 5 wrong guesses', () async {
      final auth = AuthService(passwordIterations: 1000);
      await auth.register(email: 'r@example.com', password: 'Original pass 1', displayName: 'R');
      expect(auth.requestPasswordReset('nobody@example.com'), isNull);

      final code = auth.requestPasswordReset('r@example.com')!;
      final wrong = code == '111111' ? '222222' : '111111';
      for (var i = 0; i < AuthService.maxResetAttempts; i++) {
        await expectLater(
          auth.resetPassword(email: 'r@example.com', code: wrong, newPassword: 'New password 1'),
          throwsA(isA<AuthException>()),
        );
      }
      // The right code no longer works once the attempts are used up.
      await expectLater(
        auth.resetPassword(email: 'r@example.com', code: code, newPassword: 'New password 1'),
        throwsA(isA<AuthException>()),
      );
    });

    test('a reset code only works with its own account', () async {
      final auth = AuthService(passwordIterations: 1000);
      await auth.register(email: 'a@example.com', password: 'Original pass 1', displayName: 'A');
      await auth.register(email: 'b@example.com', password: 'Original pass 1', displayName: 'B');
      final codeA = auth.requestPasswordReset('a@example.com')!;
      auth.requestPasswordReset('b@example.com');
      await expectLater(
        auth.resetPassword(email: 'b@example.com', code: codeA, newPassword: 'Hijacked pass 1'),
        throwsA(isA<AuthException>()),
      );
    });

    test('resetting the password signs out existing sessions', () async {
      final auth = AuthService(passwordIterations: 1000);
      await auth.register(email: 't@example.com', password: 'Original pass 1', displayName: 'T');
      final session = await auth.login(email: 't@example.com', password: 'Original pass 1');
      expect(auth.authenticate(session.token), isNotNull);

      final code = auth.requestPasswordReset('t@example.com')!;
      await auth.resetPassword(email: 't@example.com', code: code, newPassword: 'Brand new pass 1');
      expect(auth.authenticate(session.token), isNull);

      final fresh = await auth.login(email: 't@example.com', password: 'Brand new pass 1');
      expect(auth.authenticate(fresh.token), isNotNull);
    });

    test('tokens signed with another secret or algorithm are rejected', () async {
      final a = AuthService(passwordIterations: 1000, jwtSecret: 'a' * 40);
      final user = await a.register(email: 'j@example.com', password: 'Original pass 1', displayName: 'J');
      final token = a.generateToken(user);
      final b = AuthService(passwordIterations: 1000, jwtSecret: 'b' * 40);
      expect(b.verifyToken(token), isNull);

      final parts = token.split('.');
      final noneHeader = base64Url.encode(utf8.encode('{"alg":"none","typ":"JWT"}')).replaceAll('=', '');
      expect(a.verifyToken('$noneHeader.${parts[1]}.'), isNull);
    });

    test('free accounts cannot switch on ad-free reading', () async {
      final auth = AuthService(passwordIterations: 1000);
      final user = await auth.register(email: 'f@example.com', password: 'Original pass 1', displayName: 'F');
      expect(
        () => auth.toggleAdFree(user.id),
        throwsA(isA<AuthException>().having((e) => e.statusCode, 'status', 403)),
      );
    });
  });

  group('Rate limiting', () {
    test('blocks after the limit and reports a retry delay', () {
      final rl = RateLimiter();
      for (var i = 0; i < 3; i++) {
        expect(rl.hit('k', 3, const Duration(minutes: 1)), isNull);
      }
      expect(rl.hit('k', 3, const Duration(minutes: 1)), greaterThan(0));
      expect(rl.hit('other', 3, const Duration(minutes: 1)), isNull);
    });
  });

  group('Article storage', () {
    test('articles persist across restarts and clusters are rebuilt', () {
      final dir = Directory.systemTemp.createTempSync('readmore_articles_');
      final path = '${dir.path}${Platform.pathSeparator}a.db';
      try {
        final db1 = DatabaseService.open(dbPath: path);
        final repo1 = NewsRepository(db: db1, seedDemoContent: false);
        repo1.addArticles([
          _article('a1', title: 'Parliament passes sweeping climate transmission bill today'),
          _article(
            'a2',
            title: 'Climate transmission bill passes parliament after sweeping vote',
            source: const NewsSource(id: 'bbc-world', name: 'BBC News', slug: 'bbc', domain: 'bbc.co.uk'),
          ),
        ]);
        expect(repo1.getClusters(), isNotEmpty);
        db1.dispose();

        final db2 = DatabaseService.open(dbPath: path);
        final repo2 = NewsRepository(db: db2, seedDemoContent: false);
        expect(repo2.getArticleById('a1'), isNotNull);
        expect(repo2.getArticleById('a2'), isNotNull);
        expect(repo2.getClusters(), isNotEmpty);
        db2.dispose();
      } finally {
        dir.deleteSync(recursive: true);
      }
    });

    test('demo stories are never written to the database', () {
      final db = DatabaseService.inMemory();
      NewsRepository(db: db).incrementViews('seed-top-1');
      expect(db.loadArticles(), isEmpty);
    });

    test('old articles are pruned unless a reader saved them', () {
      final db = DatabaseService.inMemory();
      final repo = NewsRepository(db: db, seedDemoContent: false, retention: const Duration(days: 30));
      repo.addArticles([
        _article('fresh', title: 'Fresh story'),
        _article('old', title: 'Old story', age: const Duration(days: 20)),
        _article('old-saved', title: 'Old saved story', age: const Duration(days: 20)),
      ]);
      EngagementService(newsRepo: repo, db: db).saveArticle(userId: 'u1', articleId: 'old-saved');

      final removed = repo.pruneArticles(now: DateTime.now().add(const Duration(days: 15)));
      expect(removed, 1);
      expect(repo.getArticleById('old'), isNull);
      expect(repo.getArticleById('old-saved'), isNotNull);
      expect(db.loadArticles().map((a) => a.id), isNot(contains('old')));
    });

    test('comment likes are tracked per reader', () {
      final db = DatabaseService.inMemory();
      final repo = NewsRepository(db: db, seedDemoContent: false)..addArticles([_article('c1')]);
      final c = repo.addComment('c1', author: 'A', avatarUrl: 'https://x.test/a.png', text: 'Hi', userId: 'u1');

      expect(repo.toggleCommentLike(c.id, userId: 'u1')!.likes, 1);
      expect(repo.toggleCommentLike(c.id, userId: 'u2')!.likes, 2);
      expect(repo.getComments('c1', viewerId: 'u1').single.isLiked, isTrue);
      expect(repo.getComments('c1', viewerId: 'u3').single.isLiked, isFalse);

      final undo = repo.toggleCommentLike(c.id, userId: 'u1')!;
      expect(undo.isLiked, isFalse);
      expect(undo.likes, 1);
      expect(repo.getComments('c1', viewerId: 'u2').single.isLiked, isTrue);
    });
  });

  group('Feed ingestion', () {
    const feed = FeedDefinition(id: 't', name: 'T', url: 'https://example.com/rss', category: 'tech', domain: 'example.com');

    test('items without a usable date are skipped instead of shown as new', () {
      const xml = '''<?xml version="1.0"?><rss version="2.0"><channel><title>T</title>
        <item><title>Dated</title><link>https://example.com/1</link><pubDate>Wed, 25 Nov 2026 10:00:00 +0000</pubDate></item>
        <item><title>Undated</title><link>https://example.com/2</link></item>
        <item><title>Garbage date</title><link>https://example.com/3</link><pubDate>soon-ish</pubDate></item>
      </channel></rss>''';
      final items = RssParser().parseXml(xml, feed);
      expect(items.map((a) => a.title), ['Dated']);
    });

    test('future publication times are clamped to now', () {
      final future = HttpDate.format(DateTime.now().toUtc().add(const Duration(days: 2)));
      final xml = '''<?xml version="1.0"?><rss version="2.0"><channel><title>T</title>
        <item><title>Scheduled</title><link>https://example.com/s</link><pubDate>$future</pubDate></item>
      </channel></rss>''';
      final item = RssParser().parseXml(xml, feed).single;
      expect(item.publishedAt.isAfter(DateTime.now().add(const Duration(minutes: 1))), isFalse);
    });

    test('the crawler identifies itself honestly', () {
      expect(RssParser.userAgent, startsWith('ReadMoreBot/'));
      expect(RssParser.userAgent, isNot(contains('Mozilla')));
    });
  });

  group('SEO and syndication', () {
    late NewsRepository repo;
    late SeoService seo;

    setUp(() {
      repo = NewsRepository(); // includes demo stories, which must never leak
      repo.addArticles([
        _article('agg-1', title: 'Chipmaker unveils new <fast> processor & more'),
        _article(
          'own-1',
          title: 'ReadMore exclusive report',
          category: 'top',
          source: const NewsSource(id: 'readmore', name: 'ReadMore', slug: 'readmore', domain: 'readmore.news'),
        ),
      ]);
      seo = SeoService(newsRepo: repo, baseUrl: 'https://readmore.news', siteName: 'ReadMore News');
    });

    test('RSS is well-formed RSS 2.0 with RFC 822 dates, sources and no demo items', () {
      final xml = seo.generateRssFeed()!;
      final doc = XmlDocument.parse(xml);
      final items = doc.findAllElements('item').toList();
      expect(items, isNotEmpty);
      for (final item in items) {
        final pubDate = item.getElement('pubDate')!.innerText;
        expect(() => HttpDate.parse(pubDate), returnsNormally, reason: pubDate);
        expect(item.getElement('source'), isNotNull);
      }
      expect(xml, isNot(contains('(Demo)')));
      expect(xml, isNot(contains('example.com/demo')));
      final agg = items.firstWhere((i) => i.getElement('title')!.innerText.startsWith('Chipmaker'));
      expect(agg.getElement('link')!.innerText, 'https://techcrunch.com/agg-1');
    });

    test('unknown RSS sections return null (404)', () {
      expect(seo.generateRssFeed(category: 'not-a-section'), isNull);
      expect(seo.generateRssFeed(category: 'tech'), isNotNull);
    });

    test('sitemaps list only our own stories, under our publication name', () {
      final news = seo.generateGoogleNewsSitemap();
      XmlDocument.parse(news);
      expect(news, contains('<news:name>ReadMore News</news:name>'));
      expect(news, contains('own-1'));
      expect(news, isNot(contains('agg-1')));
      expect(news, isNot(contains('seed-')));

      final standard = seo.generateStandardSitemap();
      XmlDocument.parse(standard);
      expect(standard, contains('/section/tech'));
      expect(standard, isNot(contains('agg-1')));
      expect(standard, isNot(contains('<changefreq>')));
    });

    test('aggregated stories credit the publisher and point canonical to it', () {
      final agg = repo.getArticleById('agg-1')!;
      final meta = seo.generateMetaTags(agg);
      expect(meta, contains('<link rel="canonical" href="https://techcrunch.com/agg-1" />'));
      expect(meta, contains('noindex, follow'));
      expect(meta, contains('&lt;fast&gt;'));

      final graph = seo.generateJsonLd(agg)['@graph'] as List;
      final article = graph.first as Map<String, dynamic>;
      expect((article['publisher'] as Map)['name'], 'TechCrunch');
      expect(article.containsKey('dateModified'), isFalse);
      expect(article.containsKey('wordCount'), isFalse);
    });

    test('original stories are indexable with ReadMore as publisher', () {
      final own = repo.getArticleById('own-1')!;
      final meta = seo.generateMetaTags(own);
      expect(meta, contains('max-image-preview:large'));
      expect(meta, contains('href="https://readmore.news/news/top/'));
    });

    test('JSON-LD cannot break out of its script element', () {
      final json = SeoService.jsonForScript({'headline': '</script><script>alert(1)</script>'});
      expect(json, isNot(contains('</script>')));
    });

    test('story pages render crawlable HTML with a link to the publisher', () {
      final renderer = PageRenderer(seo: seo, newsRepo: repo, config: AppConfig.development());
      final html = renderer.renderArticle(repo.getArticleById('agg-1')!);
      expect(html, startsWith('<!DOCTYPE html>'));
      expect(html, contains('class="article-headline"'));
      expect(html, contains('Read the full story at TechCrunch'));
      expect(html, contains('application/ld+json'));

      final section = renderer.renderSection('tech');
      expect(section, contains('/news/tech/'));
      expect(section, isNot(contains('(Demo)')));
    });

    test('permalinks resolve to the story', () {
      final a = repo.getArticleById('agg-1')!;
      expect(repo.getArticleByPermalink('${a.slug}-${a.id}')?.id, 'agg-1');
    });
  });
}

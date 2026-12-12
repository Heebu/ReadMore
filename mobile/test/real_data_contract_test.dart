import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/app.dart';
import 'package:mobile/data/mock/mock_data.dart';
import 'package:mobile/data/services/admob_service.dart';
import 'package:mobile/data/services/audio_briefing_service.dart';
import 'package:mobile/data/services/deep_link_service.dart';
import 'package:mobile/data/services/news_repository.dart';
import 'package:mobile/data/services/notification_service.dart';
import 'package:mobile/data/services/token_storage_service.dart';
import 'package:mobile/viewmodels/ads_viewmodel.dart';
import 'package:mobile/viewmodels/news_feed_viewmodel.dart';
import 'package:mobile/viewmodels/notifications_viewmodel.dart';
import 'package:mobile/viewmodels/reader_viewmodel.dart';
import 'package:mobile/views/widgets/feed_status_banner.dart';
import 'package:news_models/news_models.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _articleJson(String id, String title) => Article(
      id: id,
      title: title,
      slug: id,
      summary: 'Summary for $title',
      originalUrl: 'https://example.com/$id',
      imageUrl: '',
      source: const NewsSource(
        id: 'src',
        name: 'Real Outlet',
        slug: 'real-outlet',
        domain: 'example.org',
      ),
      category: 'top',
      publishedAt: DateTime(2026, 12, 1),
    ).toJson();

Future<TokenStorageService> _storage([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return TokenStorageService.create();
}

void main() {
  group('Release mode (no sample data)', () {
    test('backend unreachable: no sample stories, weather, prices or tags',
        () async {
      final storage = await _storage();
      final repo = ApiNewsRepository(
        baseUrl: 'http://localhost:8085/api',
        client: MockClient((_) async => throw Exception('offline')),
        storage: storage,
        useSampleData: false,
      );
      final feed = NewsFeedViewModel(
        repository: repo,
        storage: storage,
        autoLoad: false,
      );
      expect(feed.articles, isEmpty);

      await feed.initializeFeed();
      expect(feed.articles, isEmpty);
      expect(feed.currentWeather, isNull);
      expect(feed.markets, isEmpty);
      expect(feed.trendingTags, isEmpty);
      expect(feed.fullCoverageCluster, isNull);
      expect(feed.isShowingSampleData, isFalse);
      expect(feed.isOffline, isTrue);
      expect(feed.offlineMessage, contains("couldn't reach"));
      feed.dispose();
    });

    test('keeps real articles already loaded when the backend goes away',
        () async {
      final storage = await _storage();
      var online = true;
      final repo = ApiNewsRepository(
        baseUrl: 'http://localhost:8085/api',
        client: MockClient((request) async {
          if (!online) throw Exception('offline');
          if (request.url.path.endsWith('/api/news')) {
            return http.Response(
              jsonEncode({
                'total': 1,
                'hasMore': false,
                'articles': [_articleJson('real-1', 'A real headline')],
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
        storage: storage,
        useSampleData: false,
      );
      final feed = NewsFeedViewModel(
        repository: repo,
        storage: storage,
        autoLoad: false,
      );
      await feed.initializeFeed();
      expect(feed.articles.map((a) => a.id), ['real-1']);
      expect(feed.isOffline, isFalse);

      online = false;
      await feed.retry();
      expect(feed.articles.map((a) => a.id), ['real-1']);
      expect(feed.isOffline, isTrue);
      expect(feed.offlineMessage, contains('Showing stories loaded earlier'));
      feed.dispose();
    });

    test('weather & markets follow the new widget contract', () async {
      final storage = await _storage();
      var weatherUp = true;
      final repo = ApiNewsRepository(
        baseUrl: 'http://localhost:8085/api',
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/widgets/weather')) {
            if (!weatherUp) {
              return http.Response(
                  jsonEncode({'error': 'down', 'weather': null}), 503);
            }
            return http.Response(
              jsonEncode({
                'weather': {
                  'city': 'London',
                  'country': 'United Kingdom',
                  'temperatureC': 9.4,
                  'condition': 'Overcast',
                  'iconCode': 'cloudy',
                  'humidity': 80,
                  'windSpeedKmh': 12.0,
                  'stationCode': '',
                  'airQualityIndex': 0,
                  'forecast': [],
                },
                'source': 'Open-Meteo',
                'attributionUrl': 'https://open-meteo.com/',
                'asOf': '2026-12-11T10:00:00Z',
              }),
              200,
            );
          }
          if (path.endsWith('/widgets/markets')) {
            return http.Response(
              jsonEncode({
                'sector': 'All',
                'count': 1,
                'markets': [
                  {
                    'symbol': 'BTC/USD',
                    'name': 'Bitcoin',
                    'price': 1.0,
                    'changePercent': 0.5,
                    'isPositive': true,
                    'sector': 'Crypto',
                  },
                ],
                'asOf': '2026-12-11T10:00:00Z',
                'delayed': true,
                'sources': ['CoinGecko', 'Frankfurter'],
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
        storage: storage,
        useSampleData: false,
      );
      final feed = NewsFeedViewModel(
        repository: repo,
        storage: storage,
        autoLoad: false,
      );
      await feed.setCity('London');
      expect(feed.weatherReport?.source, 'Open-Meteo');
      expect(feed.currentWeather?.stationCode, '');
      await feed.setMarketSector('All');
      expect(feed.markets.single.symbol, 'BTC/USD');
      expect(feed.marketsAttribution(),
          'Market data: CoinGecko, Frankfurter · delayed');

      weatherUp = false;
      await feed.setCity('London');
      expect(feed.currentWeather, isNull);
      feed.dispose();
    });
  });

  group('Comments, notifications & ads', () {
    late List<http.Request> requests;
    late int postStatus;
    late Map<String, dynamic> postBody;

    ApiNewsRepository buildRepo(TokenStorageService storage) {
      requests = [];
      return ApiNewsRepository(
        baseUrl: 'http://localhost:8085/api',
        client: MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (path.endsWith('/comments') && request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'comments': [
                  ArticleComment(
                    id: 'mine',
                    author: 'Me',
                    avatarUrl: '',
                    text: 'my comment',
                    timeAgo: '1m',
                    canDelete: true,
                  ).toJson(),
                  ArticleComment(
                    id: 'theirs',
                    author: 'Other',
                    avatarUrl: '',
                    text: 'their comment',
                    timeAgo: '2m',
                  ).toJson(),
                ],
              }),
              200,
            );
          }
          if (path.endsWith('/comments') && request.method == 'POST') {
            return http.Response(jsonEncode(postBody), postStatus);
          }
          if (path.endsWith('/api/comments') && request.method == 'DELETE') {
            return http.Response(
                jsonEncode({'message': 'Deleted', 'commentId': 'mine'}), 200);
          }
          if (path.endsWith('/api/comments/report')) {
            return http.Response(
              jsonEncode({
                'message': 'Thanks, our moderators will review this comment.',
                'hidden': true,
              }),
              200,
            );
          }
          if (path.endsWith('/api/comments/like')) {
            return http.Response(jsonEncode({'error': 'Sign in'}), 401);
          }
          if (path.endsWith('/api/notifications') && request.method == 'POST') {
            return http.Response(jsonEncode({'message': 'ok'}), 200);
          }
          if (path.endsWith('/api/ads') && request.method == 'POST') {
            return http.Response(
              jsonEncode({'message': 'ok', 'status': 'pending_review'}),
              201,
            );
          }
          return http.Response('{}', 200);
        }),
        storage: storage,
        useSampleData: false,
      );
    }

    test('post errors: 422 shows server text, 429 rate message, 401 sign-in',
        () async {
      final storage = await _storage();
      final repo = buildRepo(storage);
      final reader = ReaderViewModel(repository: repo);
      await reader.openArticle(
        Article.fromJson(_articleJson('real-1', 'Headline')),
        deck: [Article.fromJson(_articleJson('real-1', 'Headline'))],
      );
      expect(reader.comments.length, 2);

      postStatus = 422;
      postBody = {'error': 'Links are not allowed in comments.'};
      var outcome = await reader.postComment('buy now', author: 'Me');
      expect(outcome.ok, isFalse);
      expect(outcome.message, 'Links are not allowed in comments.');
      expect(reader.comments.length, 2);

      postStatus = 429;
      postBody = {'error': 'Too many'};
      outcome = await reader.postComment('again', author: 'Me');
      expect(outcome.message,
          "You're commenting too fast. Try again in a minute.");

      postStatus = 401;
      postBody = {'error': 'Sign in'};
      outcome = await reader.postComment('guest', author: 'Guest Reader');
      expect(outcome.needsSignIn, isTrue);
      expect(outcome.message, isNull);

      final like = await reader.toggleCommentLike('theirs');
      expect(like.needsSignIn, isTrue);
      expect(reader.comments.firstWhere((c) => c.id == 'theirs').likes, 0);
    });

    test('delete and report remove comments from the list', () async {
      final storage = await _storage();
      final repo = buildRepo(storage);
      final reader = ReaderViewModel(repository: repo);
      final article = Article.fromJson(_articleJson('real-1', 'Headline'));
      await reader.openArticle(article, deck: [article]);

      final deleted = await reader.deleteComment('mine');
      expect(deleted.ok, isTrue);
      expect(requests.last.method, 'DELETE');
      expect(requests.last.url.queryParameters['id'], 'mine');
      expect(reader.comments.any((c) => c.id == 'mine'), isFalse);

      final reported = await reader.reportComment('theirs', 'spam');
      expect(reported.ok, isTrue);
      expect(jsonDecode(requests.last.body),
          {'commentId': 'theirs', 'reason': 'spam'});
      expect(reader.comments, isEmpty);
    });

    test('mark all read sends {"all": true} for signed-in readers only',
        () async {
      final storage = await _storage({'readmore_jwt_token': 'jwt'});
      await storage.saveToken('jwt');
      final repo = buildRepo(storage);
      final notifs = NotificationsViewModel(repository: repo);
      await notifs.markAllAsRead();
      final post = requests.where((r) => r.method == 'POST').single;
      expect(jsonDecode(post.body), {'all': true});

      final guestStorage = await _storage();
      final guestRepo = buildRepo(guestStorage);
      final guestNotifs = NotificationsViewModel(repository: guestRepo);
      await guestNotifs.markAllAsRead();
      expect(requests, isEmpty);
    });

    test('ad submission reports pending_review and needs sign-in', () async {
      final ad = SponsoredAd(
        id: 'ad-1',
        title: 'T',
        description: 'D',
        sponsorName: 'S',
        targetUrl: 'https://example.com',
        placement: AdPlacement.inFeedNative,
        createdAt: DateTime(2026, 12, 1),
      );

      final guestRepo = buildRepo(await _storage());
      final guest = await AdsViewModel(repository: guestRepo).publishCampaign(ad);
      expect(guest.needsSignIn, isTrue);
      expect(requests, isEmpty);

      final storage = await _storage();
      await storage.saveToken('jwt');
      final repo = buildRepo(storage);
      final ads = AdsViewModel(repository: repo);
      final result = await ads.publishCampaign(ad);
      expect(result.ok, isTrue);
      expect(result.value, 'pending_review');
      expect(ads.ads, isEmpty);
    });
  });

  group('Sample mode', () {
    test('sample catalog uses fictional outlets and sponsors only', () {
      for (final source in MobileMockData.sources.values) {
        expect(source.name, endsWith('(Sample)'));
        expect(source.domain, 'example.com');
        expect(source.iconUrl, isNull);
      }
      for (final a in MobileMockData.sampleArticles) {
        expect(a.originalUrl, startsWith('https://example.com/sample/'));
      }
      for (final ad in MobileMockData.initialAds) {
        expect(ad.sponsorName, endsWith('(Sample)'));
        expect(ad.targetUrl, startsWith('https://example.com/'));
      }
    });

    Future<void> pump(WidgetTester tester, ApiNewsRepository repo,
        TokenStorageService storage) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        ReadMoreMobileApp(
          repository: repo,
          storage: storage,
          deepLinkService: DeepLinkService(),
          notificationService: NotificationService(),
          adMobService: AdMobService(),
          audioService: AudioBriefingService(),
          autoSyncOnStart: false,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows "Sample content — not real news" banner',
        (tester) async {
      final storage = await _storage();
      final repo = ApiNewsRepository(storage: storage, useSampleData: true);
      await pump(tester, repo, storage);
      expect(find.text(FeedStatusBanner.sampleLabel), findsOneWidget);
    });

    testWidgets('release mode offline shows Retry, not sample stories',
        (tester) async {
      final storage = await _storage();
      final repo = ApiNewsRepository(
        baseUrl: 'http://localhost:8085/api',
        client: MockClient((_) async => throw Exception('offline')),
        storage: storage,
        useSampleData: false,
      );
      await pump(tester, repo, storage);
      final context = tester.element(find.byType(FeedStatusBanner));
      await tester.runAsync(
          () => Provider.of<NewsFeedViewModel>(context, listen: false)
              .initializeFeed());
      await tester.pumpAndSettle();

      expect(find.text(FeedStatusBanner.sampleLabel), findsNothing);
      expect(find.text('RETRY'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('(Sample)'), findsNothing);
    });
  });
}

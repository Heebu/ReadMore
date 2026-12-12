import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:read_more_web/data/mock_data.dart';
import 'package:read_more_web/data/services/api_news_service.dart';
import 'package:test/test.dart';

/// Offline unit tests (no backend needed) for the "never invent news, prices
/// or weather" contract of [ApiNewsService].
void main() {
  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  ApiNewsService serviceWith(
    Future<http.Response> Function(http.Request req) handler, {
    bool sample = false,
    String? token,
  }) {
    final service = ApiNewsService(
      baseUrl: 'http://test/api',
      client: MockClient(handler),
      useSampleData: sample,
    );
    service.setAuthToken(token);
    return service;
  }

  Future<http.Response> unreachable(http.Request _) async => throw http.ClientException('offline');

  group('sample data gating', () {
    test('production mode shows no sample content and reports offline', () async {
      final service = serviceWith(unreachable);
      expect(service.isShowingSampleData, isFalse);
      expect(service.getArticles(), isEmpty);
      expect(service.getWeather('New York'), isNull);
      expect(service.getMarketTickers(), isEmpty);
      expect(service.getTrendingTags(), isEmpty);
      expect(service.getSponsoredAds(), isEmpty);
      expect(service.getFullCoverageCluster(), isNull);

      await service.syncAllAsync();
      expect(service.isOffline, isTrue);
      expect(service.getArticles(), isEmpty);
      expect(service.weatherStateFor('New York'), WidgetLoadState.unavailable);
      expect(service.marketsStateFor(null), WidgetLoadState.unavailable);
    });

    test('sample mode shows labelled sample content until the backend answers', () async {
      var online = false;
      final service = serviceWith((req) async {
        if (!online) throw http.ClientException('offline');
        if (req.url.path.endsWith('/news')) {
          return json({'articles': <Object>[]});
        }
        return json({}, 404);
      }, sample: true);

      expect(service.isShowingSampleData, isTrue);
      expect(service.getArticles(), isNotEmpty);
      expect(service.getArticles().every((a) => a.source.name.endsWith('(Sample)')), isTrue);

      online = true;
      await service.fetchArticlesAsync();
      expect(service.isShowingSampleData, isFalse);
      expect(service.getArticles(), isEmpty);
      expect(service.getTrendingTags(), isEmpty);
    });

    test('real articles already loaded stay when the backend drops', () async {
      var online = true;
      final article = WebMockData.sampleArticles.first.toJson();
      final service = serviceWith((req) async {
        if (!online) throw http.ClientException('offline');
        if (req.url.path.endsWith('/news')) return json({'articles': [article]});
        return json({}, 404);
      });
      await service.fetchArticlesAsync();
      expect(service.getArticles(), hasLength(1));

      online = false;
      await service.syncAllAsync();
      expect(service.isOffline, isTrue);
      expect(service.getArticles(), hasLength(1));
    });
  });

  group('sample catalog is fictional', () {
    test('no real outlets, brands or domains', () {
      for (final a in WebMockData.sampleArticles) {
        expect(a.source.name, endsWith('(Sample)'));
        expect(a.source.domain, 'example.com');
        expect(a.source.iconUrl, isNull);
        expect(a.originalUrl, startsWith('https://example.com/sample/'));
      }
      for (final e in WebMockData.clusterTimeline) {
        expect(e.sourceName, endsWith('(Sample)'));
      }
      for (final ad in WebMockData.initialAds) {
        expect(ad.sponsorName, endsWith('(Sample)'));
        expect(ad.targetUrl, startsWith('https://example.com/'));
        expect(ad.impressions, 0);
        expect(ad.clicks, 0);
      }
    });
  });

  group('weather & markets', () {
    test('weather 200 carries attribution; station/AQI may be unknown', () async {
      final service = serviceWith((req) async => json({
            'weather': {
              'city': 'Lagos',
              'country': 'NG',
              'temperatureC': 29.4,
              'condition': 'Cloudy',
              'iconCode': 'cloudy',
              'humidity': 80,
              'windSpeedKmh': 9.0,
              'stationCode': '',
              'airQualityIndex': 0,
              'forecast': <Object>[],
            },
            'source': 'Open-Meteo',
            'attributionUrl': 'https://open-meteo.com/',
            'asOf': '2026-12-11T10:00:00Z',
          }));
      final w = await service.fetchWeatherAsync('Lagos');
      expect(w, isNotNull);
      expect(w!.stationCode, isEmpty);
      expect(w.airQualityIndex, 0);
      expect(service.weatherStateFor('Lagos'), WidgetLoadState.ready);
      expect(service.weatherAttributionFor('Lagos')!.label, 'Weather: Open-Meteo');
    });

    test('weather 503 is unavailable, never a default', () async {
      final service = serviceWith((req) async => json({'error': 'upstream down', 'weather': null}, 503));
      expect(await service.fetchWeatherAsync('Paris'), isNull);
      expect(service.weatherStateFor('Paris'), WidgetLoadState.unavailable);
    });

    test('markets envelope parses sources/delayed and allows empty lists', () async {
      final service = serviceWith((req) async {
        if (req.url.queryParameters['sector'] == 'Crypto') {
          return json({
            'sector': 'Crypto',
            'count': 1,
            'markets': [
              {'symbol': 'BTC/USD', 'name': 'Bitcoin', 'price': 1.0, 'changePercent': 0.1, 'isPositive': true, 'sector': 'Crypto'},
            ],
            'asOf': '2026-12-11T10:00:00Z',
            'delayed': true,
            'sources': ['CoinGecko', 'Frankfurter'],
          });
        }
        return json({'sector': 'All', 'count': 0, 'markets': <Object>[], 'asOf': null, 'delayed': true, 'sources': <Object>[]});
      });
      final crypto = await service.fetchMarketTickersAsync(sector: 'Crypto');
      expect(crypto, hasLength(1));
      expect(service.marketsAttributionFor('Crypto')!.label, 'Market data: CoinGecko, Frankfurter · delayed');

      final all = await service.fetchMarketTickersAsync();
      expect(all, isEmpty);
      expect(service.marketsStateFor(null), WidgetLoadState.ready);
    });
  });

  group('comments', () {
    test('guests are told to sign in without hitting the network', () async {
      var calls = 0;
      final service = serviceWith((req) async {
        calls++;
        return json({}, 500);
      });
      final post = await service.submitCommentAsync('a1', author: 'x', avatarUrl: '', text: 'hi');
      expect(post.needsSignIn, isTrue);
      expect((await service.likeCommentAsync('c1')).needsSignIn, isTrue);
      expect(calls, 0);
    });

    test('422 shows the spam-filter reason; 429 shows the rate-limit message', () async {
      var status = 422;
      final service = serviceWith(
        (req) async => json({'error': status == 422 ? 'Links are not allowed.' : 'slow down'}, status),
        token: 't',
      );
      final rejected = await service.submitCommentAsync('a1', author: 'x', avatarUrl: '', text: 'spam');
      expect(rejected.ok, isFalse);
      expect(rejected.userMessage, 'Links are not allowed.');

      status = 429;
      final limited = await service.submitCommentAsync('a1', author: 'x', avatarUrl: '', text: 'again');
      expect(limited.userMessage, "You're commenting too fast. Try again in a minute.");
    });

    test('delete and report hit the documented endpoints', () async {
      final seen = <String>[];
      final service = serviceWith((req) async {
        seen.add('${req.method} ${req.url.path}?${req.url.query} ${req.body}');
        if (req.method == 'DELETE') return json({'message': 'Deleted', 'commentId': 'c1'});
        return json({'message': 'Thanks, our moderators will review this comment.', 'hidden': true});
      }, token: 't');

      expect((await service.deleteCommentAsync('c1')).ok, isTrue);
      final report = await service.reportCommentAsync('c2', reason: 'spam');
      expect(report.ok, isTrue);
      expect(report.data, isTrue);
      expect(seen[0], startsWith('DELETE /api/comments?id=c1'));
      expect(seen[1], contains('POST /api/comments/report'));
      expect(seen[1], contains('"reason":"spam"'));
    });
  });

  group('notifications & ads', () {
    test('mark all read sends {"all": true} only for signed-in readers', () async {
      final bodies = <String>[];
      final guest = serviceWith((req) async {
        bodies.add(req.body);
        return json({});
      });
      await guest.markAllNotificationsReadAsync();
      expect(bodies, isEmpty);

      final reader = serviceWith((req) async {
        bodies.add(req.body);
        return json({});
      }, token: 't');
      expect(await reader.markAllNotificationsReadAsync(), isTrue);
      expect(jsonDecode(bodies.single), {'all': true});
    });

    test('ad submission reports pending_review and needs sign-in', () async {
      final ad = WebMockData.initialAds.first;
      final guest = serviceWith((req) async => json({}, 500));
      expect((await guest.createAdCampaignAsync(ad)).needsSignIn, isTrue);

      final reader = serviceWith((req) async => json({'status': 'pending_review', 'ad': ad.toJson()}, 201), token: 't');
      final result = await reader.createAdCampaignAsync(ad);
      expect(result.ok, isTrue);
      expect(result.data, 'pending_review');
      expect(reader.getSponsoredAds(), isEmpty);
    });
  });
}
